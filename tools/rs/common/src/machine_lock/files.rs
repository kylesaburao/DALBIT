//! Lock-file primitives, the ports of machine_lock.py's `_open`, `_try_flock`, `_read_holder`, `_write_details` and
//! `_holders_text`. Each open is a fresh open file description, so its flock is independent of every other open,
//! in this process or another.

use std::fs::{File, OpenOptions, TryLockError};
use std::io;
use std::os::unix::fs::{FileExt, OpenOptionsExt};
use std::path::Path;

use super::{LOCK_FILE_MODE, LOCK_HOLDER_SEPARATOR, LOCK_HOLDER_SLOTS, LOCK_HOLDER_UNKNOWN};
use crate::template::fill;

/// The flock kind a lock call takes.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum Mode {
    /// `LOCK_EX`.
    Exclusive,
    /// `LOCK_SH`.
    Shared,
}

/// Characters Python's `str.strip()` removes that Rust's `char::is_whitespace` keeps (the information separators
/// U+001C to U+001F).
const PYTHON_EXTRA_SPACE: std::ops::RangeInclusive<char> = '\u{1c}'..='\u{1f}';
/// Python's universal newlines, which text-mode reads turn into `\n`.
const CRLF: &str = "\r\n";
const CR: &str = "\r";
const LF: &str = "\n";

/// Opens (creating) a lock file read-write with [`LOCK_FILE_MODE`], like `os.open(path, O_RDWR | O_CREAT, mode)`.
pub(super) fn open(path: &Path) -> io::Result<File> {
    OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .mode(LOCK_FILE_MODE)
        .open(path)
}

/// Takes the flock, blocking, retrying when a signal interrupts the wait (as Python does).
pub(super) fn lock(file: &File, mode: Mode) -> io::Result<()> {
    loop {
        let result = match mode {
            Mode::Exclusive => file.lock(),
            Mode::Shared => file.lock_shared(),
        };
        match result {
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            other => return other,
        }
    }
}

/// Takes the flock without blocking: false when another open holds it.
pub(super) fn try_lock(file: &File, mode: Mode) -> io::Result<bool> {
    let result = match mode {
        Mode::Exclusive => file.try_lock(),
        Mode::Shared => file.try_lock_shared(),
    };
    match result {
        Ok(()) => Ok(true),
        Err(TryLockError::WouldBlock) => Ok(false),
        Err(TryLockError::Error(error)) => Err(error),
    }
}

/// A lock file's holder details, stripped, or [`LOCK_HOLDER_UNKNOWN`] when it is empty. Read like Python's
/// `open(path, encoding="utf-8", errors="replace").read().strip()`.
pub(super) fn read_holder(path: &Path) -> io::Result<String> {
    let bytes = std::fs::read(path)?;
    let text = String::from_utf8_lossy(&bytes).replace(CRLF, LF).replace(CR, LF);
    let holder = text.trim_matches(|c: char| c.is_whitespace() || PYTHON_EXTRA_SPACE.contains(&c));
    Ok(if holder.is_empty() {
        LOCK_HOLDER_UNKNOWN.to_owned()
    } else {
        holder.to_owned()
    })
}

/// Replaces a lock file's contents with `details`: truncate, then write at offset 0.
pub(super) fn write_details(file: &File, details: &str) -> io::Result<()> {
    file.set_len(0)?;
    file.write_all_at(details.as_bytes(), 0)
}

/// The details of the holders of the slot files `paths`, one entry per holder (in first-seen order) with its slot
/// count, joined by [`LOCK_HOLDER_SEPARATOR`].
pub(super) fn holders_text<P: AsRef<Path>>(paths: &[P]) -> io::Result<String> {
    let mut counts: Vec<(String, usize)> = Vec::new();
    for path in paths {
        let holder = read_holder(path.as_ref())?;
        match counts.iter_mut().find(|(seen, _)| *seen == holder) {
            Some((_, count)) => *count += 1,
            None => counts.push((holder, 1)),
        }
    }
    let entries: Vec<String> = counts
        .iter()
        .map(|(holder, count)| fill(LOCK_HOLDER_SLOTS, &[("holder", holder), ("count", &count.to_string())]))
        .collect();
    Ok(entries.join(LOCK_HOLDER_SEPARATOR))
}
