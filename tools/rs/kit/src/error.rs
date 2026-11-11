//! The crate's error, [`KitError`]: a source not read, text outside Luau's grammar, a statement Luau itself would
//! stop on, or a lookup that can't give a value (absent, of another type, or outside the static subset).

use std::fmt;
use std::io;
use std::path::PathBuf;

/// Where in Kit's sources something is: a repo-relative file and a line, from 1.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Place {
    /// The file, relative to the repo root (a `KIT_MODULES` entry or [`crate::PLAN_MODULE`]).
    pub file: String,
    /// The line, from 1.
    pub line: usize,
}

impl fmt::Display for Place {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}:{}", self.file, self.line)
    }
}

/// What went wrong.
#[derive(Debug)]
pub enum KitError {
    /// A source file that couldn't be read.
    Read {
        /// The file.
        path: PathBuf,
        /// The read's error.
        source: io::Error,
    },
    /// A source file that isn't UTF-8.
    NotUtf8 {
        /// The file.
        path: PathBuf,
    },
    /// The entry module requires a sibling more than once, or a module requires itself in a loop.
    Require {
        /// Where.
        place: Place,
        /// What is wrong.
        reason: String,
    },
    /// Text the tokenizer doesn't read (an unclosed string, a stray character).
    Lex {
        /// Where.
        place: Place,
        /// What is wrong.
        reason: String,
    },
    /// Tokens outside Luau's grammar as this crate parses it.
    Parse {
        /// Where.
        place: Place,
        /// What was expected or found.
        reason: String,
    },
    /// A statement Luau itself would stop on when it runs Kit (indexing a number, assigning a global), or a module
    /// that doesn't return a table.
    Eval {
        /// Where.
        place: Place,
        /// What is wrong.
        reason: String,
    },
    /// An empty lookup path where a value is needed.
    EmptyPath,
    /// A lookup whose path names nothing (`nil`).
    NotFound {
        /// The path, `Kit.A.B`.
        path: String,
    },
    /// A lookup through a value that isn't a table.
    NotATable {
        /// The path up to the value that isn't a table.
        path: String,
        /// The value's type.
        found: &'static str,
    },
    /// A lookup whose value has another type.
    WrongType {
        /// The path.
        path: String,
        /// The type asked for.
        expected: &'static str,
        /// The value's type.
        found: &'static str,
    },
    /// A lookup whose value Kit only knows when it runs: it comes from an expression outside the static subset, or
    /// a loop, branch or call may change it (the crate docs list the subset).
    NotStatic {
        /// The path.
        path: String,
        /// The statement or expression that decides it.
        place: Place,
        /// Why it isn't static.
        reason: String,
    },
    /// A table that holds itself, so it has no tree form.
    Cycle {
        /// The path of the table met again.
        path: String,
    },
}

impl fmt::Display for KitError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Read { path, source } => write!(f, "kit: can't read {}: {source}", path.display()),
            Self::NotUtf8 { path } => write!(f, "kit: {} isn't UTF-8", path.display()),
            Self::Require { place, reason } => write!(f, "kit: {place}: require: {reason}"),
            Self::Lex { place, reason } => write!(f, "kit: {place}: {reason}"),
            Self::Parse { place, reason } => write!(f, "kit: {place}: parse: {reason}"),
            Self::Eval { place, reason } => write!(f, "kit: {place}: {reason}"),
            Self::EmptyPath => f.write_str("kit: an empty path names no value"),
            Self::NotFound { path } => write!(f, "kit: {path} is nil"),
            Self::NotATable { path, found } => write!(f, "kit: {path} is a {found}, not a table"),
            Self::WrongType { path, expected, found } => write!(f, "kit: {path} is a {found}, not a {expected}"),
            Self::NotStatic { path, place, reason } => {
                write!(f, "kit: {path} isn't static: {reason} ({place})")
            }
            Self::Cycle { path } => write!(f, "kit: {path} holds itself"),
        }
    }
}

impl std::error::Error for KitError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Read { source, .. } => Some(source),
            _ => None,
        }
    }
}
