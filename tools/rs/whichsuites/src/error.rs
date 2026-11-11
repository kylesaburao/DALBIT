//! The crate's errors: each is a point where the Python tool stops with a traceback (exit 1), or one the Rust tool
//! meets before the Python one could (no repo to read).

use std::fmt;

/// Why a run stopped.
#[derive(Debug)]
pub enum Error {
    /// A pattern didn't compile.
    Pattern(regex::Error),
    /// A file or program couldn't be read or started.
    Io {
        /// What was being done.
        what: String,
        /// The OS's error.
        source: std::io::Error,
    },
    /// A git command the Python runs with `check=True` failed.
    Git(String),
    /// A file Python opens in strict UTF-8 wasn't UTF-8.
    Decode(String),
    /// The current folder is in no git repo.
    NoRepo(String),
    /// The numerics manifest's dependencies are of a type Python's `set()` raises on.
    ManifestType(String),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Error::Pattern(error) => write!(f, "a pattern didn't compile: {error}"),
            Error::Io { what, source } => write!(f, "{what}: {source}"),
            Error::Git(what) => write!(f, "git failed: {what}"),
            Error::Decode(path) => write!(f, "{path} is not UTF-8"),
            Error::NoRepo(why) => write!(f, "not in a git repo: {why}"),
            Error::ManifestType(what) => write!(f, "the numerics manifest's dependencies can't be a set: {what}"),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Error::Pattern(error) => Some(error),
            Error::Io { source, .. } => Some(source),
            _ => None,
        }
    }
}

impl From<regex::Error> for Error {
    fn from(error: regex::Error) -> Self {
        Error::Pattern(error)
    }
}
