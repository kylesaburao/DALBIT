//! The crate's error: an invalid id or message, a tier table line that doesn't parse, or a table file not read.

use std::fmt;
use std::io;
use std::path::PathBuf;

/// What went wrong.
#[derive(Debug)]
pub enum Error {
    /// A check id that isn't a valid [`crate::CheckId`].
    CheckId {
        /// The text given.
        id: String,
        /// Why it isn't valid.
        reason: &'static str,
    },
    /// An element id that isn't a valid [`crate::ElementId`].
    ElementId {
        /// The text given.
        id: String,
        /// Why it isn't valid.
        reason: &'static str,
    },
    /// A message or note that holds a line break, which would split its line.
    /// Caller text (a note, a message or an element id) holding [`crate::FAIL_WORD`] or [`crate::WARN_WORD`], which
    /// only a failure's or a warning's own line may hold.
    ReservedWord {
        /// The text given.
        text: String,
        /// The word it holds.
        word: &'static str,
    },
    MultiLine {
        /// The text given.
        text: String,
    },
    /// A tier table line that doesn't parse, or repeats an earlier entry.
    Table {
        /// The line's number, from 1.
        line: usize,
        /// What is wrong with it.
        problem: TableProblem,
    },
    /// A tier table file that couldn't be read.
    Read {
        /// The file.
        path: PathBuf,
        /// The read's error.
        source: io::Error,
    },
}

/// What is wrong with a tier table line.
#[derive(Debug, PartialEq, Eq)]
pub enum TableProblem {
    /// The line doesn't have its kind's fields.
    Malformed(&'static str),
    /// A tier word other than `blocking` or `warning`.
    UnknownTier(String),
    /// An id on the line isn't valid (the id error's text).
    BadId(String),
    /// The check already has a tier on an earlier line.
    DuplicateCheck {
        /// The earlier line.
        first: usize,
    },
    /// The check already excepts this pair, in either order, on an earlier line.
    DuplicateException {
        /// The earlier line.
        first: usize,
    },
    /// An exception with no `# reason`.
    MissingReason,
    /// An exception pairing an element with itself.
    SelfPair,
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::CheckId { id, reason } => write!(f, "check id {id:?}: {reason}"),
            Self::ElementId { id, reason } => write!(f, "element id {id:?}: {reason}"),
            Self::MultiLine { text } => write!(f, "line text holds a line break: {text:?}"),
            Self::ReservedWord { text, word } => write!(f, "line text holds the reserved word {word}: {text:?}"),
            Self::Table { line, problem } => write!(f, "tier table line {line}: {problem}"),
            Self::Read { path, source } => write!(f, "tier table {}: {source}", path.display()),
        }
    }
}

impl fmt::Display for TableProblem {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Malformed(what) => write!(f, "malformed: {what}"),
            Self::UnknownTier(word) => write!(f, "unknown tier {word:?}"),
            Self::BadId(text) => f.write_str(text),
            Self::DuplicateCheck { first } => write!(f, "the check's tier is already on line {first}"),
            Self::DuplicateException { first } => write!(f, "the pair is already excepted on line {first}"),
            Self::MissingReason => write!(f, "an exception needs a `# reason`"),
            Self::SelfPair => write!(f, "an exception pairs two different elements"),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Read { source, .. } => Some(source),
            _ => None,
        }
    }
}
