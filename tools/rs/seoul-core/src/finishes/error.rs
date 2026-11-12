//! [`FinishError`]: a finish key that isn't one, doesn't resolve, or wasn't declared by the node writing it.

use std::fmt;

use kit::KitError;

/// What went wrong with a finish key.
#[derive(Debug)]
pub enum FinishError {
    /// Text that isn't a finish key (`rows::is_finish`).
    NotAKey {
        /// The text.
        key: String,
    },
    /// A key whose entry Kit or the context module can't give.
    Unknown {
        /// The key.
        key: String,
        /// Why.
        source: KitError,
    },
    /// A key whose entry isn't a swatch (`{ material, colour, Transparency? }` or a material).
    NotASwatch {
        /// The key.
        key: String,
        /// What it is instead.
        reason: String,
    },
    /// A row's finish its node didn't declare as an input.
    Undeclared {
        /// The key.
        key: String,
    },
}

impl fmt::Display for FinishError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotAKey { key } => write!(f, "{key:?} isn't a finish key"),
            Self::Unknown { key, source } => write!(f, "finish {key:?} names no entry: {source}"),
            Self::NotASwatch { key, reason } => write!(f, "finish {key:?} isn't a swatch: {reason}"),
            Self::Undeclared { key } => write!(f, "finish {key:?} isn't among the node's declared finishes"),
        }
    }
}

impl std::error::Error for FinishError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Unknown { source, .. } => Some(source),
            _ => None,
        }
    }
}
