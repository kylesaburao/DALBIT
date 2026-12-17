//! The copy step: journal lines not yet in the progress tree go to `progress/<YYYY-MM-DD>/<writer>.jsonl`, the date
//! being the UTC date of each line's `t`, in seq order, verbatim. The flushed position is derived from the tree
//! itself (the last `seq` of each writer's files), so it survives a lost worktree or an interrupted flush; a file
//! that ends in a partial line (a write cut short) is cut back to its last whole line first.

use std::collections::{BTreeMap, BTreeSet};
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};

use crate::event::KEY_T;
use crate::journal::{self, JOURNAL_EXTENSION, TAIL_WINDOW};
use crate::{json, names};

/// The folder in the progress branch that holds the date folders.
pub const PROGRESS_DIR: &str = "progress";
/// A date's length, `YYYY-MM-DD`, the start of `t`.
const DATE_LEN: usize = 10;
/// The positions of a date's dashes.
const DATE_DASHES: [usize; 2] = [4, 7];
/// The line separator.
const NEWLINE: u8 = b'\n';

/// What a copy did.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Copied {
    /// Lines copied.
    pub events: usize,
    /// The writers they came from.
    pub writers: BTreeSet<String>,
}

/// The date of a line's `t`, when it starts with `YYYY-MM-DD`.
fn date(line: &str) -> Option<&str> {
    let t = json::plain_string_field(line, KEY_T)?;
    let date = t.get(..DATE_LEN)?;
    let shaped = date.char_indices().all(|(at, c)| {
        if DATE_DASHES.contains(&at) {
            c == '-'
        } else {
            c.is_ascii_digit()
        }
    });
    shaped.then_some(date)
}

/// The writers with a journal under `root`, sorted, with their journals.
fn journals(root: &Path) -> io::Result<Vec<(String, PathBuf)>> {
    let dir = journal::dir(root);
    if !dir.exists() {
        return Ok(Vec::new());
    }
    let mut found = Vec::new();
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        let writer = path.file_stem().and_then(|stem| stem.to_str()).map(str::to_owned);
        if path.extension().is_some_and(|ext| ext == JOURNAL_EXTENSION)
            && let Some(writer) = writer.filter(|writer| names::is_writer(writer))
        {
            found.push((writer, path));
        }
    }
    found.sort();
    Ok(found)
}

/// Cuts `path` back to its last whole line when it ends in a partial one.
fn repair(path: &Path) -> io::Result<()> {
    let mut file = OpenOptions::new().read(true).write(true).open(path)?;
    let len = file.metadata()?.len();
    let mut window = TAIL_WINDOW;
    loop {
        let start = len.saturating_sub(window);
        file.seek(SeekFrom::Start(start))?;
        let mut buf = Vec::new();
        (&mut file).take(len - start).read_to_end(&mut buf)?;
        if buf.last().is_none_or(|last| *last == NEWLINE) {
            return Ok(());
        }
        if let Some(at) = buf.iter().rposition(|b| *b == NEWLINE) {
            return file.set_len(start + at as u64 + 1);
        }
        if start == 0 {
            return file.set_len(0);
        }
        window = window.saturating_mul(2);
    }
}

/// The last `seq` of `writer` in the progress tree `tree` (0 when it has none), repairing each of its files first.
pub fn flushed_seq(tree: &Path, writer: &str) -> io::Result<u64> {
    let progress = tree.join(PROGRESS_DIR);
    if !progress.exists() {
        return Ok(0);
    }
    let mut last = 0;
    for entry in fs::read_dir(progress)? {
        let file = entry?.path().join(journal::file_name(writer));
        if !file.is_file() {
            continue;
        }
        repair(&file)?;
        let opened = File::open(&file)?;
        let len = opened.metadata()?.len();
        last = last.max(journal::tail(opened, len)?.last_seq);
    }
    Ok(last)
}

/// Journals are ordered by sequence. Read back to the last sequence confirmed by the progress
/// tree, bounded by the snapshot length so a later append remains for the next flush.
fn pending_bytes(mut file: impl Read + Seek, len: u64, after: u64) -> io::Result<Vec<u8>> {
    let mut window = if after == 0 { len } else { TAIL_WINDOW };
    loop {
        let start = len.saturating_sub(window);
        file.seek(SeekFrom::Start(start))?;
        let mut bytes = Vec::new();
        (&mut file).take(len - start).read_to_end(&mut bytes)?;
        if start == 0 {
            return Ok(bytes);
        }
        let mut lines = bytes.split(|byte| *byte == NEWLINE);
        // Neither boundary fragment is evidence of a completed sequence.
        lines.next();
        lines.next_back();
        if lines.filter_map(journal::line_seq).any(|seq| seq <= after) {
            let first = bytes.iter().position(|byte| *byte == NEWLINE).unwrap_or(bytes.len());
            bytes.drain(..first);
            return Ok(bytes);
        }
        window = window.saturating_mul(2);
    }
}

/// The whole lines of `journal` with a `seq` above `after` and a dated `t`, by date, each date's lines in seq order
/// (a trailing partial line is left for the next flush).
fn new_lines(journal: &Path, after: u64) -> io::Result<BTreeMap<String, Vec<u8>>> {
    let file = File::open(journal)?;
    let bytes = pending_bytes(&file, file.metadata()?.len(), after)?;
    let whole = bytes
        .iter()
        .rposition(|b| *b == NEWLINE)
        .map_or(&bytes[..0], |end| &bytes[..end]);
    let mut by_seq: BTreeMap<u64, (String, &[u8])> = BTreeMap::new();
    for line in whole.split(|b| *b == NEWLINE) {
        let Some(seq) = journal::line_seq(line).filter(|seq| *seq > after) else {
            continue;
        };
        let Some(date) = std::str::from_utf8(line).ok().and_then(date) else {
            continue;
        };
        by_seq.entry(seq).or_insert_with(|| (date.to_owned(), line));
    }
    let mut by_date: BTreeMap<String, Vec<u8>> = BTreeMap::new();
    for (date, line) in by_seq.into_values() {
        let out = by_date.entry(date).or_default();
        out.extend_from_slice(line);
        out.push(NEWLINE);
    }
    Ok(by_date)
}

/// Copies every journal line under `root` not yet in the progress tree `tree` into it.
pub fn copy(root: &Path, tree: &Path) -> io::Result<Copied> {
    let mut copied = Copied::default();
    for (writer, journal) in journals(root)? {
        let after = flushed_seq(tree, &writer)?;
        for (date, bytes) in new_lines(&journal, after)? {
            let dir = tree.join(PROGRESS_DIR).join(&date);
            fs::create_dir_all(&dir)?;
            let path = dir.join(journal::file_name(&writer));
            let mut file = OpenOptions::new().append(true).create(true).open(path)?;
            file.write_all(&bytes)?;
            copied.events += bytes.iter().filter(|b| **b == NEWLINE).count();
            copied.writers.insert(writer.clone());
        }
    }
    Ok(copied)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn warm_flush_reads_only_the_tail() {
        let history = "{\"seq\":1}\n".repeat(TAIL_WINDOW as usize);
        let bytes = pending_bytes(io::Cursor::new(history.as_bytes()), history.len() as u64, 1).unwrap();
        assert!(!bytes.is_empty() && bytes.len() as u64 <= TAIL_WINDOW);
    }

    #[test]
    fn a_date_is_the_start_of_t() {
        assert_eq!(date("{\"t\":\"2026-11-11T23:01:02.345Z\"}"), Some("2026-11-11"));
        assert_eq!(date("{\"t\":\"20261111T2301\"}"), None);
        assert_eq!(date("{\"seq\":1}"), None);
    }
}
