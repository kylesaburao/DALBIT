//! The watcher's typed error: why a pass couldn't run.

use std::fmt;
use std::io;

/// Why a pass couldn't run.
#[derive(Debug)]
pub enum WatchError {
    /// A program didn't start.
    Spawn {
        /// The program.
        program: String,
        /// The failure.
        source: io::Error,
    },
    /// A program ran and exited non-zero (or by a signal).
    Exited {
        /// The command line.
        command: String,
        /// Its exit code, when it had one.
        code: Option<i32>,
        /// Its stderr, trimmed.
        stderr: String,
    },
    /// A file or folder couldn't be read or written.
    Io {
        /// What was being done, with its path.
        what: String,
        /// The failure.
        source: io::Error,
    },
    /// A command had no program.
    EmptyCommand,
    /// which_suites printed something the watcher can't read: its first line.
    UnreadablePlan(String),
}

impl fmt::Display for WatchError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Spawn { program, source } => write!(f, "{program} didn't start: {source}"),
            Self::Exited { command, code, stderr } => match code {
                Some(code) => write!(f, "`{command}` exited {code}: {stderr}"),
                None => write!(f, "`{command}` was stopped by a signal: {stderr}"),
            },
            Self::Io { what, source } => write!(f, "{what}: {source}"),
            Self::EmptyCommand => write!(f, "a command with no program"),
            Self::UnreadablePlan(first) => write!(f, "which_suites printed an unexpected first line: {first}"),
        }
    }
}

impl std::error::Error for WatchError {}

impl WatchError {
    /// An [`WatchError::Io`] for `what`.
    pub fn io(what: impl Into<String>, source: io::Error) -> Self {
        Self::Io {
            what: what.into(),
            source,
        }
    }
}
