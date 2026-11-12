//! The crate's error, [`BelowError`].

use std::fmt;

/// What went wrong.
#[derive(Debug)]
pub enum BelowError {
    /// seoul-core failed (a row, the decoder, the encoder).
    Core(seoul_core::SeoulError),
    /// A page didn't parse, resolve or render.
    Luau(luaupage::Error),
    /// A Kit value couldn't be read.
    Kit(kit::KitError),
    /// A file couldn't be read or written.
    Io(String),
    /// The committed pages don't hold what the node reads, or hold it in another shape.
    Page(String),
    /// A rule the node asserts doesn't hold (a clearance, the lobby's least depth, a missing Meta tuple).
    Rule(String),
}

impl fmt::Display for BelowError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::Luau(e) => write!(f, "luaupage: {e}"),
            Self::Kit(e) => write!(f, "kit: {e}"),
            Self::Io(reason) => write!(f, "io: {reason}"),
            Self::Page(reason) => write!(f, "page: {reason}"),
            Self::Rule(reason) => write!(f, "rule: {reason}"),
        }
    }
}

impl std::error::Error for BelowError {}

impl From<seoul_core::SeoulError> for BelowError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<luaupage::Error> for BelowError {
    fn from(e: luaupage::Error) -> Self {
        Self::Luau(e)
    }
}

impl From<kit::KitError> for BelowError {
    fn from(e: kit::KitError) -> Self {
        Self::Kit(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, BelowError>;

/// A page error.
pub fn page(reason: impl Into<String>) -> BelowError {
    BelowError::Page(reason.into())
}

/// A rule error.
pub fn rule(reason: impl Into<String>) -> BelowError {
    BelowError::Rule(reason.into())
}
