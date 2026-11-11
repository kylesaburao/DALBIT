//! A run's log read as it grows: each [`LogTail::read_new`] reads only the bytes appended since the last read, and
//! keeps what the waiter needs from the complete lines: the first DONE line's exit code, the lock the run is queued
//! for by its lock lines, and the FAIL lines for the grouped report.

use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};

use common::machine_lock::{Lock, LockLine, lock_line};
use common::runlog::DONE_PREFIX;

use crate::report::FAIL_WORD;

/// The byte that ends a log line.
const NEWLINE: u8 = b'\n';
/// A carriage return before the newline, dropped from the line.
const CARRIAGE_RETURN: char = '\r';

/// The log at a path, read from where the last read stopped.
#[derive(Debug)]
pub struct LogTail {
    path: PathBuf,
    offset: u64,
    partial: Vec<u8>,
    done: Option<String>,
    queued: Option<Lock>,
    fails: Vec<String>,
}

impl LogTail {
    /// A tail of the log at `path`, which need not exist yet.
    pub fn new(path: &Path) -> Self {
        Self {
            path: path.to_owned(),
            offset: 0,
            partial: Vec::new(),
            done: None,
            queued: None,
            fails: Vec::new(),
        }
    }

    /// Reads the bytes appended since the last read and takes in each complete line. A log that doesn't exist yet
    /// reads as empty; a log shorter than what was read (made again from empty) is read again from its start.
    pub fn read_new(&mut self) -> io::Result<()> {
        let mut file = match File::open(&self.path) {
            Ok(file) => file,
            Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(()),
            Err(error) => return Err(error),
        };
        if file.metadata()?.len() < self.offset {
            *self = Self::new(&self.path);
        }
        file.seek(SeekFrom::Start(self.offset))?;
        let mut bytes = Vec::new();
        let read = file.read_to_end(&mut bytes)?;
        self.offset += u64::try_from(read).map_err(io::Error::other)?;
        self.partial.extend_from_slice(&bytes);
        while let Some(end) = self.partial.iter().position(|&byte| byte == NEWLINE) {
            let line: Vec<u8> = self.partial.drain(..=end).collect();
            self.take_line(&line[..end]);
        }
        Ok(())
    }

    /// Takes in the last line when it has no newline yet: called once the run has ended, so it can't grow further.
    pub fn finish(&mut self) {
        if !self.partial.is_empty() {
            let line = std::mem::take(&mut self.partial);
            self.take_line(&line);
        }
    }

    /// The exit code text of the log's first DONE line (the text after [`DONE_PREFIX`]), once one is read.
    pub fn done(&self) -> Option<&str> {
        self.done.as_deref()
    }

    /// The lock the run is queued for by its log: the lock of the last waiting line read, until a taken line ends
    /// the wait ([`LOCK_TAKEN`](common::machine_lock::LOCK_TAKEN) ends a machine or multi-slot wait,
    /// [`FULL_SUITE_TAKEN`](common::machine_lock::FULL_SUITE_TAKEN) a full-suite wait).
    pub fn queued(&self) -> Option<Lock> {
        self.queued
    }

    /// The FAIL lines read so far, in order.
    pub fn fails(&self) -> &[String] {
        &self.fails
    }

    fn take_line(&mut self, bytes: &[u8]) {
        let text = String::from_utf8_lossy(bytes);
        let line = text.strip_suffix(CARRIAGE_RETURN).unwrap_or(&text);
        if self.done.is_none()
            && let Some(code) = line.strip_prefix(DONE_PREFIX)
        {
            self.done = Some(code.trim().to_owned());
        }
        match lock_line(line) {
            Some(LockLine::Waiting(lock)) => self.queued = Some(lock),
            Some(LockLine::Taken(taken)) if self.queued.is_some_and(|queued| ends_wait(taken, queued)) => {
                self.queued = None;
            }
            Some(LockLine::Taken(_)) | None => {}
        }
        if line.contains(FAIL_WORD) {
            self.fails.push(line.to_owned());
        }
    }
}

/// True when the taken line of `taken` ends a wait for `queued`: the machine pool's taken line ends a multi-slot
/// wait too, since a multi-slot taker that waited for its slots prints it once it holds them.
fn ends_wait(taken: Lock, queued: Lock) -> bool {
    taken == queued || (taken == Lock::Machine && queued == Lock::Multi)
}
