//! The check's errors as the Python exceptions they port, each displayed as Python's `str()` of it, so a FAIL line
//! reads as generate_numerics.py's `FAIL scene numerical package: <str(error)>`.

use std::fmt;
use std::io;
use std::path::Path;

use crate::py;

/// The text Rust's io errors end with, after the OS's own words (` (os error N)`).
const OS_ERROR_TAIL: &str = " (os error ";

/// What stopped a check.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Error {
    /// A `ValueError`: its message.
    Value(String),
    /// A `KeyError`: the key's repr.
    Key(String),
    /// An `OSError`: Python's `[Errno N] <strerror>: '<file>'`.
    Os(String),
    /// An exception the Python's `main` doesn't catch (`TypeError`, `IndexError`): the last line of its traceback,
    /// `<Type>: <message>`; the run still fails.
    Uncaught(String),
}

impl Error {
    /// Whether generate_numerics.py's `main` catches it (`OSError`, `ValueError`, `KeyError`) and prints its FAIL line.
    #[must_use]
    pub fn is_caught(&self) -> bool {
        !matches!(self, Self::Uncaught(_))
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Value(text) | Self::Key(text) | Self::Os(text) | Self::Uncaught(text) => f.write_str(text),
        }
    }
}

impl std::error::Error for Error {}

/// The crate's result.
pub type Result<T> = std::result::Result<T, Error>;

/// A `ValueError` with `message`.
pub fn value<T>(message: impl Into<String>) -> Result<T> {
    Err(Error::Value(message.into()))
}

/// A `KeyError` for a string key.
#[must_use]
pub fn key(name: &str) -> Error {
    Error::Key(py::repr_str(name))
}

/// A `TypeError` the Python would not catch.
#[must_use]
pub fn type_error(message: &str) -> Error {
    Error::Uncaught(format!("TypeError: {message}"))
}

/// An `OSError` from `error`, naming `file` as Python's `open` does.
#[must_use]
pub fn os(error: &io::Error, file: Option<&Path>) -> Error {
    let Some(errno) = error.raw_os_error() else {
        return Error::Os(error.to_string());
    };
    let words = io::Error::from_raw_os_error(errno).to_string();
    let strerror = words.find(OS_ERROR_TAIL).map_or(words.as_str(), |at| &words[..at]);
    Error::Os(match file {
        Some(file) => format!("[Errno {errno}] {strerror}: {}", py::repr_str(&file.to_string_lossy())),
        None => format!("[Errno {errno}] {strerror}"),
    })
}

/// A failure of the shared bundle (a read, a copy, the luau run) as an `OSError` holding its line.
impl From<luaubundle::Error> for Error {
    fn from(error: luaubundle::Error) -> Self {
        Self::Os(error.0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_read_as_python_prints_them() {
        let missing = io::Error::from_raw_os_error(2);
        assert_eq!(
            os(&missing, Some(Path::new("/nonexist/x"))).to_string(),
            "[Errno 2] No such file or directory: '/nonexist/x'"
        );
        assert_eq!(
            os(&io::Error::from_raw_os_error(32), None).to_string(),
            "[Errno 32] Broken pipe"
        );
        assert_eq!(key("formatVersion").to_string(), "'formatVersion'");
    }
}
