//! idfill's errors: what it couldn't read or write, each naming the file and line.

use std::fmt;
use std::io;
use std::path::PathBuf;

/// What idfill couldn't do.
#[derive(Debug)]
pub enum Error {
    /// A file system call failed: the step, the path and the OS error.
    Io {
        /// The step, for example `"read"`.
        op: &'static str,
        /// The path it was done on.
        path: PathBuf,
        /// The error.
        source: io::Error,
    },
    /// A file that isn't the table it should be: the file, the line's number (from 1, 0 for the header's absence) and why.
    Format {
        /// The file.
        file: String,
        /// The line's number, from 1.
        line: usize,
        /// What is wrong.
        reason: String,
    },
}

impl Error {
    /// An [`Error::Io`] for `op` on `path`.
    pub fn io(op: &'static str, path: impl Into<PathBuf>, source: io::Error) -> Self {
        Self::Io {
            op,
            path: path.into(),
            source,
        }
    }

    /// An [`Error::Format`] for line `line` of `file`.
    pub fn format(file: &str, line: usize, reason: impl Into<String>) -> Self {
        Self::Format {
            file: file.to_owned(),
            line,
            reason: reason.into(),
        }
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { op, path, source } => write!(f, "{op} {}: {source}", path.display()),
            Self::Format { file, line: 0, reason } => write!(f, "{file}: {reason}"),
            Self::Format { file, line, reason } => write!(f, "{file}:{line}: {reason}"),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } => Some(source),
            Self::Format { .. } => None,
        }
    }
}
