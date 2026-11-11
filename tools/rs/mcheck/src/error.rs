//! mcheck's typed error and the exit code of each kind (the contract: 0 written, 2 usage, 1 not written).

use std::fmt;
use std::io;
use std::path::PathBuf;

use crate::flush::FlushError;

/// The exit code of a call whose line was written, whatever the notify did.
pub const WRITTEN_EXIT: i32 = 0;
/// The exit code of a bad command line.
pub const USAGE_EXIT: i32 = 2;
/// The exit code of a call whose journal line couldn't be written, and of a flush that failed.
pub const NOT_WRITTEN_EXIT: i32 = 1;

/// Why a call failed.
#[derive(Debug)]
pub enum McheckError {
    /// The command line is wrong: a missing or unknown argument, or a value outside its allowed form.
    Usage(String),
    /// The shared root couldn't be found (not in a git repository and no root override).
    Root(String),
    /// The journal couldn't be opened, locked, read or written.
    Journal {
        /// The journal file.
        path: PathBuf,
        /// The failure.
        source: io::Error,
    },
    /// A flush failed.
    Flush(FlushError),
}

impl McheckError {
    /// The process exit code for this error.
    pub fn exit_code(&self) -> i32 {
        match self {
            Self::Usage(_) => USAGE_EXIT,
            Self::Root(_) | Self::Journal { .. } | Self::Flush(_) => NOT_WRITTEN_EXIT,
        }
    }
}

impl fmt::Display for McheckError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Usage(reason) => write!(f, "usage: {reason}"),
            Self::Root(reason) => write!(f, "no root: {reason}"),
            Self::Journal { path, source } => write!(f, "journal {} not written: {source}", path.display()),
            Self::Flush(error) => write!(f, "flush failed: {error}"),
        }
    }
}

impl std::error::Error for McheckError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Journal { source, .. } => Some(source),
            Self::Flush(error) => Some(error),
            Self::Usage(_) | Self::Root(_) => None,
        }
    }
}
