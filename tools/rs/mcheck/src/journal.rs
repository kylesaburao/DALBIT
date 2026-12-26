//! The writer's journal, `<root>/status/journal/<writer>.jsonl` (the contract's "Writer and sequence"). [`append`]
//! takes an exclusive flock on the journal, reads only its end back to the last complete line's `seq`, appends the
//! next line in one write (on a fresh line when the journal ends in a partial one), fsyncs and unlocks, so several
//! processes with one writer name stay ordered.

use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};

use crate::event::{KEY_KIND, KEY_OWNER, KEY_SEQ, KEY_T, KEY_TASK, KIND_START};
use crate::json;
use crate::names;

mod generation;
pub use generation::current_path;
pub(crate) use generation::write;

/// The journal folder under the root.
pub const JOURNAL_DIR: [&str; 2] = ["status", "journal"];
/// A journal file's extension.
pub const JOURNAL_EXTENSION: &str = "jsonl";
/// The first read from a journal's end; doubled until it holds a complete line with a `seq`.
pub const TAIL_WINDOW: u64 = 4096;
/// How much of each journal's end the start-owner lookup reads.
pub const OWNER_SCAN_BYTES: u64 = 64 * 1024;
/// The line separator.
const NEWLINE: u8 = b'\n';

/// The journal folder of `root`.
pub fn dir(root: &Path) -> PathBuf {
    JOURNAL_DIR
        .iter()
        .fold(root.to_path_buf(), |path, part| path.join(part))
}

/// A writer's file name, `<writer>.jsonl` (a dot in the writer's name stays: it is not an extension).
pub fn file_name(writer: &str) -> String {
    format!("{writer}.{JOURNAL_EXTENSION}")
}

/// The journal of `writer` under `root`.
pub fn path(root: &Path, writer: &str) -> PathBuf {
    dir(root).join(file_name(writer))
}

/// What a journal's end says.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Tail {
    /// The `seq` of the last complete line that has one; 0 when none does.
    pub last_seq: u64,
    /// True when the journal ends in a partial line (no final newline).
    pub ends_mid_line: bool,
}

/// The `seq` of one complete line (without its newline), when it is a whole object with one.
pub fn line_seq(line: &[u8]) -> Option<u64> {
    let line = std::str::from_utf8(line).ok()?;
    json::is_object(line).then(|| json::int_field(line, KEY_SEQ)).flatten()
}

/// Reads `len` bytes' end of `file` backwards, a growing window at a time, to the last complete line with a `seq`.
pub fn tail(mut file: impl Read + Seek, len: u64) -> io::Result<Tail> {
    if len == 0 {
        return Ok(Tail {
            last_seq: 0,
            ends_mid_line: false,
        });
    }
    let mut window = TAIL_WINDOW;
    loop {
        let start = len.saturating_sub(window);
        let buf = read_range(&mut file, start, len)?;
        let ends_mid_line = buf.last() != Some(&NEWLINE);
        if let Some(end) = buf.iter().rposition(|b| *b == NEWLINE) {
            let pieces: Vec<&[u8]> = buf[..end].split(|b| *b == NEWLINE).collect();
            // The first piece is cut by the window unless the window starts the file.
            let first_whole = usize::from(start > 0);
            let found = pieces.iter().skip(first_whole).rev().find_map(|piece| line_seq(piece));
            if let Some(last_seq) = found {
                return Ok(Tail {
                    last_seq,
                    ends_mid_line,
                });
            }
        }
        if start == 0 {
            return Ok(Tail {
                last_seq: 0,
                ends_mid_line,
            });
        }
        window = window.saturating_mul(2);
    }
}

/// The bytes `start..end` of `file`.
fn read_range(file: &mut (impl Read + Seek), start: u64, end: u64) -> io::Result<Vec<u8>> {
    file.seek(SeekFrom::Start(start))?;
    let mut buf = Vec::new();
    file.take(end - start).read_to_end(&mut buf)?;
    Ok(buf)
}

/// Takes the exclusive flock on `file`, retrying when a signal interrupts the wait.
fn lock(file: &File) -> io::Result<()> {
    loop {
        match file.lock() {
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            other => return other,
        }
    }
}

/// A complete final object missing its LF still owns its sequence.
fn final_seq(mut file: &File, len: u64) -> io::Result<Option<u64>> {
    let mut window = TAIL_WINDOW;
    loop {
        let start = len.saturating_sub(window);
        let bytes = read_range(&mut file, start, len)?;
        let split = bytes.iter().rposition(|byte| *byte == NEWLINE);
        if start == 0 || split.is_some() {
            return Ok(line_seq(&bytes[split.map_or(0, |i| i + 1)..]));
        }
        window = window.saturating_mul(2);
    }
}

/// Appends the line `render(seq)` gives for the next `seq` to the journal at `path`, under its flock, in one write
/// with fsync; returns the line (with its newline, without any fresh-line prefix). Makes the folder when missing.
pub fn append(path: &Path, render: impl FnOnce(u64) -> String) -> io::Result<String> {
    append_with(path, render, |_, _, _| Ok(()))
}

fn append_with(
    path: &Path,
    render: impl FnOnce(u64) -> String,
    reserve: impl FnOnce(&File, u64, u64) -> io::Result<()>,
) -> io::Result<String> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    let file = OpenOptions::new().read(true).append(true).create(true).open(path)?;
    lock(&file)?;
    let len = file.metadata()?.len();
    let tail = tail(&file, len)?;
    // A complete JSON event torn just before LF becomes visible when we finish the line.
    // Reserve its sequence under the same writer lock before rendering the next event.
    let mut last = tail.last_seq;
    if tail.ends_mid_line
        && let Some(seq) = final_seq(&file, len)?
    {
        last = last.max(seq);
    }
    let seq = last
        .checked_add(1)
        .ok_or_else(|| io::Error::other("journal sequence exhausted"))?;
    let line = render(seq);
    let mut bytes = Vec::with_capacity(line.len() + 1);
    if tail.ends_mid_line {
        bytes.push(NEWLINE);
    }
    bytes.extend_from_slice(line.as_bytes());
    reserve(&file, len + bytes.len() as u64, seq)?;
    (&file).write_all(&bytes)?;
    file.sync_all()?;
    file.unlock()?;
    Ok(line)
}

/// The owner of `task`'s latest start (by `t`) in the last [`OWNER_SCAN_BYTES`] of every journal under `root`, when
/// one is found and its owner is a writer name. Unreadable journals are skipped.
pub fn start_owner(root: &Path, task: &str) -> Option<String> {
    let needle = format!("\"{KEY_TASK}\":\"{task}\",\"{KEY_KIND}\":\"{KIND_START}\",");
    let mut journals: Vec<PathBuf> = fs::read_dir(dir(root))
        .ok()?
        .filter_map(|entry| entry.ok().map(|entry| entry.path()))
        .filter(|path| path.extension().is_some_and(|ext| ext == JOURNAL_EXTENSION))
        .collect();
    journals.sort();
    let mut best: Option<(String, String)> = None;
    for journal in &journals {
        let Ok(mut file) = File::open(journal) else { continue };
        let Ok(len) = file.metadata().map(|meta| meta.len()) else {
            continue;
        };
        let start = len.saturating_sub(OWNER_SCAN_BYTES);
        let Ok(buf) = read_range(&mut file, start, len) else {
            continue;
        };
        let text = String::from_utf8_lossy(&buf);
        let Some(end) = text.rfind(char::from(NEWLINE)) else {
            continue;
        };
        let lines = text[..end].split(char::from(NEWLINE)).skip(usize::from(start > 0));
        for line in lines.filter(|line| json::is_object(line) && line.contains(&needle)) {
            let t = json::plain_string_field(line, KEY_T);
            let owner = json::plain_string_field(line, KEY_OWNER).filter(|owner| names::is_writer(owner));
            if let (Some(t), Some(owner)) = (t, owner)
                && best.as_ref().is_none_or(|(best_t, _)| t >= best_t.as_str())
            {
                best = Some((t.to_owned(), owner.to_owned()));
            }
        }
    }
    best.map(|(_, owner)| owner)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    fn tail_of(text: &str) -> Tail {
        tail(Cursor::new(text.as_bytes()), text.len() as u64).unwrap()
    }

    #[test]
    fn the_tail_skips_a_partial_line_and_bad_lines() {
        assert_eq!(
            tail_of(""),
            Tail {
                last_seq: 0,
                ends_mid_line: false
            }
        );
        assert_eq!(
            tail_of("{\"seq\":3}\n"),
            Tail {
                last_seq: 3,
                ends_mid_line: false
            }
        );
        assert_eq!(
            tail_of("{\"seq\":3}\n{\"seq\":4,\"t\":\"2"),
            Tail {
                last_seq: 3,
                ends_mid_line: true
            }
        );
        assert_eq!(
            tail_of("{\"seq\":3}\n{\"seq\":4,\"t\n"),
            Tail {
                last_seq: 3,
                ends_mid_line: false
            }
        );
        assert_eq!(
            tail_of("{\"seq\":9"),
            Tail {
                last_seq: 0,
                ends_mid_line: true
            }
        );
    }

    #[test]
    fn the_tail_grows_its_window_past_a_long_line() {
        let long = format!("{{\"seq\":5,\"text\":\"{}\"}}\n", "x".repeat(3 * TAIL_WINDOW as usize));
        let text = format!("{{\"seq\":4}}\n{long}garbage\n");
        assert_eq!(tail_of(&text).last_seq, 5);
        let text = format!("{{\"seq\":4}}\n{}\n", "y".repeat(3 * TAIL_WINDOW as usize));
        assert_eq!(tail_of(&text).last_seq, 4);
    }
}
