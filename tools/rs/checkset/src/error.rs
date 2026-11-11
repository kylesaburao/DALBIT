//! What stops a selection: metadata that can't be read, or a command that can't run or fails.

use std::fmt;

/// A stop, printed as one `checkset: error: <reason>` line.
#[derive(Debug)]
pub enum Error {
    /// `cargo metadata`'s output isn't the JSON expected.
    Metadata(serde_json::Error),
    /// A crate's manifest or dependency path lies outside the workspace root.
    OutsideRoot(String),
    /// A command couldn't start, or exited nonzero (the command, then its stderr or the start error).
    Command(String, String),
    /// A bad command line.
    Usage(String),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Error::Metadata(error) => write!(f, "cargo metadata: {error}"),
            Error::OutsideRoot(path) => write!(f, "{path} is outside the workspace root"),
            Error::Command(command, detail) => write!(f, "{command}: {}", detail.trim_end()),
            Error::Usage(reason) => write!(f, "{reason}"),
        }
    }
}

impl From<serde_json::Error> for Error {
    fn from(error: serde_json::Error) -> Self {
        Error::Metadata(error)
    }
}
