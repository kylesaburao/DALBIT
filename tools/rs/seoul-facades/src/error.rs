//! The crate's one error type.

use std::fmt;

use crate::names::StudyFn;

/// What went wrong.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum FacadeError {
    /// A study function whose wave-1 package hasn't ported it yet.
    Unported(StudyFn),
    /// A key that a name table doesn't hold.
    UnknownKey {
        /// The table's type.
        table: &'static str,
        /// The key read.
        key: String,
    },
    /// An element id that isn't of the form `towers.<tower>.<kind>.<b>.<f>.<t>`: the text read.
    ElementId(String),
    /// A data file cut from the study (`data/`) that doesn't hold what its reader expects.
    Data {
        /// The file, under `data/`.
        file: &'static str,
        /// What is wrong with it.
        detail: String,
    },
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, FacadeError>;

impl fmt::Display for FacadeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unported(func) => {
                write!(
                    f,
                    "{} (study line {}): unported (its package hasn't filled it)",
                    func.as_str(),
                    func.line()
                )
            }
            Self::UnknownKey { table, key } => write!(f, "{table}: no key {key:?}"),
            Self::ElementId(text) => write!(f, "{text:?} is not an element id (towers.<tower>.<kind>.<b>.<f>.<t>)"),
            Self::Data { file, detail } => write!(f, "data/{file}: {detail}"),
        }
    }
}

impl std::error::Error for FacadeError {}
