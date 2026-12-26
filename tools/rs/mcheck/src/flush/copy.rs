//! Plan append-only progress files from a fixed snapshot of complete journal events.
//! Only bytes already in that plan may survive an interrupted write or staging operation.
use super::FlushError;
use super::snapshot::{self, Files};
use crate::{event, journal, names};
use std::collections::BTreeSet;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::path::Path;

/// The folder in the progress branch that holds the date folders.
pub const PROGRESS_DIR: &str = "progress";

fn invalid(path: &str) -> FlushError {
    FlushError::Setup(format!("unverified progress data at {path}"))
}

// Deserialize directly so duplicate identity keys are errors even when their values agree.
#[derive(serde::Deserialize)]
struct Header<'a> {
    id: &'a str,
    writer: &'a str,
    seq: u64,
    t: &'a str,
    kind: &'a str,
}

pub(super) struct Journals {
    files: Files,
    writers: BTreeSet<String>,
}

impl Journals {
    pub fn read(root: &Path) -> Result<Self, FlushError> {
        let mut result = Self {
            files: Files::new(),
            writers: BTreeSet::new(),
        };
        let mut dir = root.to_owned();
        let io = |err| FlushError::io("read journal snapshot", err);
        for component in journal::JOURNAL_DIR {
            dir.push(component);
            if !dir.try_exists().map_err(io)? && !dir.is_symlink() {
                return Ok(result);
            }
            if !fs::symlink_metadata(&dir).map_err(io)?.is_dir() {
                return Err(invalid(component));
            }
        }
        for entry in fs::read_dir(dir).map_err(io)? {
            let path = entry.map_err(io)?.path();
            if !path.extension().is_some_and(|ext| ext == journal::JOURNAL_EXTENSION) {
                continue;
            }
            let writer = path
                .file_stem()
                .and_then(|s| s.to_str())
                .filter(|s| names::is_writer(s))
                .ok_or_else(|| invalid("writer name"))?;
            if !fs::symlink_metadata(&path).map_err(io)?.is_file() {
                return Err(invalid(writer));
            }
            let file = File::open(path.as_path()).map_err(io)?;
            let len = file.metadata().map_err(io)?.len();
            let mut bytes = Vec::new();
            file.take(len).read_to_end(&mut bytes).map_err(io)?;
            if bytes.len() as u64 != len {
                return Err(invalid(writer));
            }
            result.add(writer, &bytes)?;
        }
        Ok(result)
    }

    fn add(&mut self, writer: &str, bytes: &[u8]) -> Result<(), FlushError> {
        self.writers.insert(writer.to_owned());
        let mut last = 0;
        for row in bytes.split_inclusive(|b| *b == b'\n') {
            let Some(body) = row.strip_suffix(b"\n") else {
                break;
            };
            // A crash can leave a partial line before the next whole event.
            if !body.ends_with(b"}") {
                continue;
            }
            let Header {
                id,
                writer: author,
                seq,
                t,
                kind,
            } = serde_json::from_slice(body).map_err(|_| invalid(writer))?;
            if seq <= last || author != writer || id != event::id(writer, seq) || kind.is_empty() {
                return Err(invalid(writer));
            }
            let day = chrono::NaiveDateTime::parse_from_str(t, event::TIME_FORMAT)
                .map_err(|_| invalid(writer))?
                .date();
            let path = format!("{PROGRESS_DIR}/{day}/{}", journal::file_name(writer));
            self.files.entry(path).or_default().extend_from_slice(row);
            last = seq;
        }
        Ok(())
    }

    /// An existing file for a local writer must be an exact whole-line prefix of that day's journal.
    pub fn check(&self, files: &Files) -> Result<(), FlushError> {
        for (path, data) in files {
            if let Some(writer) = writer_of(path)
                && self.writers.contains(writer)
                && (!data.ends_with(b"\n") || !self.files.get(path).is_some_and(|expected| expected.starts_with(data)))
            {
                return Err(invalid(path));
            }
        }
        Ok(())
    }

    pub fn plan(&self, head: &Files) -> Result<Plan, FlushError> {
        self.check(head)?;
        let mut end = head.clone();
        end.extend(self.files.clone());
        let changes = self.changes(head, &end)?;
        Ok(Plan { end, changes })
    }

    /// Prove the delta of one commit against the journal and derive its message from the actual additions.
    pub fn changes(&self, base: &Files, end: &Files) -> Result<Changes, FlushError> {
        self.check(end)?;
        let mut result = Changes::default();
        if base.keys().any(|key| !end.contains_key(key)) {
            return Err(invalid("deleted file"));
        }
        for (path, data) in end {
            if base.get(path) == Some(data) {
                continue;
            }
            let before = base.get(path).map_or(&[][..], Vec::as_slice);
            let writer = writer_of(path)
                .filter(|_| self.files.contains_key(path))
                .ok_or_else(|| invalid(path))?;
            if !before.is_empty() && !before.ends_with(b"\n") {
                return Err(invalid(path));
            }
            let added = data.strip_prefix(before).ok_or_else(|| invalid(path))?;
            result.events += added.iter().filter(|b| **b == b'\n').count();
            result.writers.insert(writer.to_owned());
            result.paths.push(path.clone());
        }
        Ok(result)
    }
}

fn writer_of(path: &str) -> Option<&str> {
    let file = path.strip_prefix(PROGRESS_DIR)?.strip_prefix('/')?.rsplit('/').next()?;
    file.strip_suffix(journal::JOURNAL_EXTENSION)?.strip_suffix('.')
}

#[derive(Default)]
pub(super) struct Changes {
    pub events: usize,
    pub paths: Vec<String>,
    writers: BTreeSet<String>,
}

impl Changes {
    pub fn message(&self) -> String {
        let writers: Vec<_> = self.writers.iter().map(String::as_str).collect();
        format!("progress: {} events, {}", self.events, writers.join(", "))
    }
}

pub(super) struct Plan {
    pub end: Files,
    pub changes: Changes,
}

impl Plan {
    fn validate(&self, head: &Files, actual: &Files) -> Result<(), FlushError> {
        for (path, data) in head {
            if !actual.get(path).is_some_and(|bytes| bytes.starts_with(data)) {
                return Err(invalid(path));
            }
        }
        for (path, bytes) in actual {
            if !self.end.get(path).is_some_and(|data| data.starts_with(bytes)) {
                return Err(invalid(path));
            }
        }
        Ok(())
    }

    pub fn apply(&self, tree: &Path, head: &Files) -> Result<(), FlushError> {
        let index = snapshot::tracked(tree, None)?;
        let working = snapshot::working(tree)?;
        self.validate(head, &index)?;
        self.validate(head, &working)?;
        if index.keys().any(|path| !working.contains_key(path)) {
            return Err(invalid("missing staged file"));
        }
        for path in &self.changes.paths {
            let io = |e| FlushError::io(format!("append {path}"), e);
            let full = tree.join(path);
            let parent = full.parent().ok_or_else(|| invalid(path))?;
            fs::create_dir_all(parent).map_err(io)?;
            let len = working.get(path).map_or(0, Vec::len);
            let mut file = OpenOptions::new()
                .append(true)
                .create_new(!working.contains_key(path))
                .open(&full)
                .map_err(io)?;
            file.write_all(&self.end[path][len..]).map_err(io)?;
        }
        Ok(())
    }
}
