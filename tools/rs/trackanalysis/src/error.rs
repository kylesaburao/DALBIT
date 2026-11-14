//! The tool's one error: a message naming what failed.

use std::fmt;

/// What stopped a run, as one line.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Error(pub String);

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for Error {}

/// The crate's result.
pub type Result<T> = std::result::Result<T, Error>;

/// An error from anything displayable.
pub fn err<T>(message: impl fmt::Display) -> Result<T> {
    Err(Error(message.to_string()))
}
