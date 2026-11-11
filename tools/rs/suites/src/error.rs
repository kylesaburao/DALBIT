//! The crate's error type.

use std::fmt;
use std::io;

/// What can stop a run before or outside a suite's own result.
#[derive(Debug)]
pub enum Error {
    /// A file couldn't be read: its path and why.
    Read(String, String),
    /// A git command failed: the command and its stderr or error.
    Git(String, String),
    /// An I/O failure: what was being done and the error.
    Io(String, io::Error),
    /// A regular expression constant didn't compile (a bug in a constant).
    Pattern(regex::Error),
    /// The whichsuites crate's discovery or walk failed.
    Which(whichsuites::error::Error),
    /// The result cache failed: why.
    Cache(String),
}

impl Error {
    /// An I/O error while doing `what`.
    pub fn io(what: impl Into<String>, error: io::Error) -> Self {
        Self::Io(what.into(), error)
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Read(path, why) => write!(f, "cannot read {path}: {why}"),
            Self::Git(cmd, why) => write!(f, "{cmd} failed: {why}"),
            Self::Io(what, error) => write!(f, "{what}: {error}"),
            Self::Pattern(error) => write!(f, "a pattern didn't compile: {error}"),
            Self::Which(error) => write!(f, "{error}"),
            Self::Cache(why) => write!(f, "result cache: {why}"),
        }
    }
}

impl std::error::Error for Error {}

impl From<regex::Error> for Error {
    fn from(error: regex::Error) -> Self {
        Self::Pattern(error)
    }
}

impl From<cache::CacheError> for Error {
    fn from(error: cache::CacheError) -> Self {
        Self::Cache(error.to_string())
    }
}

impl From<whichsuites::error::Error> for Error {
    fn from(error: whichsuites::error::Error) -> Self {
        Self::Which(error)
    }
}
