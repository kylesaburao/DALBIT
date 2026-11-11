//! [`GateError`]: what stops a run where the Python gate would stop with a traceback (a tool that timed out, a file
//! that can't be read, output it can't index). The binary prints it on stderr and exits 1, the Python's exit code
//! for an uncaught exception.

use std::fmt;
use std::io;
use std::path::{Path, PathBuf};

/// Why the gate stopped.
#[derive(Debug)]
pub enum GateError {
    /// Where the Python raises (a `KeyError`, a `TypeError`, a `TimeoutExpired` it doesn't catch).
    Crash(String),
    /// A file operation failed.
    Io {
        /// What was being done.
        what: &'static str,
        /// On which path.
        path: PathBuf,
        /// The error.
        source: io::Error,
    },
    /// The run already printed why it stops (Python's `sys.exit(code)` after a FAIL line).
    Exit(i32),
    /// A command couldn't be started.
    Spawn {
        /// The program.
        program: String,
        /// The error.
        source: io::Error,
    },
}

impl GateError {
    /// A [`GateError::Crash`].
    pub fn crash(why: impl Into<String>) -> Self {
        Self::Crash(why.into())
    }

    /// A [`GateError::Io`].
    pub fn io(what: &'static str, path: &Path, source: io::Error) -> Self {
        Self::Io {
            what,
            path: path.to_owned(),
            source,
        }
    }
}

impl fmt::Display for GateError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Crash(why) => f.write_str(why),
            Self::Io { what, path, source } => write!(f, "{what} {}: {source}", path.display()),
            Self::Spawn { program, source } => write!(f, "{program} didn't start: {source}"),
            Self::Exit(code) => write!(f, "exit {code}"),
        }
    }
}

impl std::error::Error for GateError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } | Self::Spawn { source, .. } => Some(source),
            Self::Crash(_) | Self::Exit(_) => None,
        }
    }
}

impl From<crate::py::ops::TypeError> for GateError {
    fn from(error: crate::py::ops::TypeError) -> Self {
        Self::Crash(error.to_string())
    }
}
