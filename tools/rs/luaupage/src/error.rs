//! The crate's one error type: a value the writer can't put in a page, a page set that can't be cut, a page the reader
//! can't read (with its line and column), or a page tree that doesn't resolve.

use std::fmt;
use std::io;
use std::path::PathBuf;

use geom::GeomError;

/// What went wrong.
#[derive(Debug)]
pub enum Error {
    /// A number that can't be written: not finite, or off the lattice's range.
    Number(GeomError),
    /// A map key given twice.
    DuplicateKey {
        /// The key.
        key: String,
    },
    /// A local, type, module or field name that isn't a Luau name the writer may use.
    Name {
        /// The name given.
        name: String,
        /// Why it can't be used.
        reason: &'static str,
    },
    /// A header line the writer can't emit.
    Header {
        /// The line given.
        line: String,
        /// Why it can't be emitted.
        reason: &'static str,
    },
    /// A value or type the writer has no layout for.
    Unsupported {
        /// What it is.
        what: &'static str,
    },
    /// A page set whose element spans don't cover its row list exactly.
    Spans {
        /// The row list's key.
        key: String,
        /// Rows in the list.
        rows: usize,
        /// Rows the spans add up to.
        spanned: usize,
    },
    /// An element span with no rows: an element with no rows in a list is left out of that list's spans.
    EmptyElement {
        /// The element's id.
        element: String,
        /// The row list's key.
        key: String,
    },
    /// A pageable key whose value isn't a list of flat numeric rows.
    NotRows {
        /// The key.
        key: String,
    },
    /// One element's rows don't fit a page under the cap, and an element is never cut.
    ElementTooLarge {
        /// The element's id.
        element: String,
        /// The row list's key.
        key: String,
        /// The smallest page holding it alone, in bytes.
        bytes: usize,
        /// The cap.
        cap: usize,
    },
    /// A module that stays above the cap with every pageable list moved to pages.
    ModuleTooLarge {
        /// The module's name.
        module: String,
        /// Its size in bytes.
        bytes: usize,
        /// The cap.
        cap: usize,
    },
    /// Page text outside the subset the reader takes.
    Read {
        /// The line, from 1.
        line: usize,
        /// The column, from 1, in bytes (a tab is one column).
        column: usize,
        /// What was wrong there.
        problem: ReadProblem,
    },
    /// A page tree whose requires, locals or joins don't resolve.
    Resolve {
        /// The module (the require path, or the entry file's name) where it failed.
        module: String,
        /// What didn't resolve.
        problem: ResolveProblem,
    },
    /// An error inside a required module, with that module's name.
    InModule {
        /// The module.
        module: String,
        /// Its error.
        source: Box<Error>,
    },
    /// A page file that couldn't be read.
    Io {
        /// The file.
        path: PathBuf,
        /// The read's error.
        source: io::Error,
    },
}

/// What the reader found outside its subset.
#[derive(Debug, PartialEq, Eq)]
pub enum ReadProblem {
    /// A character no token starts with.
    UnexpectedChar(char),
    /// A string or long comment with no end.
    Unterminated(&'static str),
    /// A string escape the reader doesn't take, or one that makes text that isn't UTF-8.
    BadEscape,
    /// A number token that doesn't parse.
    BadNumber(String),
    /// A token other than the one the grammar needs there.
    Expected {
        /// What the grammar needs.
        expected: &'static str,
        /// The token found.
        found: String,
    },
    /// A table with both positional and keyed fields.
    MixedTable,
    /// A table with a key given twice.
    DuplicateKey(String),
    /// A call other than `require` and the paging join.
    UnknownCall(String),
    /// A `local function` other than the paging join's exact source.
    UnknownFunction,
    /// A `local` with a type annotation that isn't the type the statement before exported.
    UntypedLocal(String),
    /// A `Page.Key` slice outside a join's argument.
    SliceOutsideJoin,
    /// A `type` statement other than the rebasing join's exact source.
    UnknownSource,
}

/// What didn't resolve in a page tree.
#[derive(Debug, PartialEq, Eq)]
pub enum ResolveProblem {
    /// A name no local of the page defines.
    UnknownLocal(String),
    /// A require path that isn't `./<Name>`.
    RequirePath(String),
    /// A module that requires itself, directly or through others.
    Cycle(String),
    /// A join slice whose page has no such key, or whose value isn't a list.
    Slice {
        /// The page's local.
        local: String,
        /// The key.
        key: String,
    },
    /// A join slice taken twice.
    SliceTaken {
        /// The page's local.
        local: String,
        /// The key.
        key: String,
    },
    /// The rebasing join's data doesn't hold together (a page, its spec, a link or an anchor).
    Rejoin(String),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Number(e) => write!(f, "luaupage: {e}"),
            Self::DuplicateKey { key } => write!(f, "luaupage: the key {key:?} is given twice"),
            Self::Name { name, reason } => write!(f, "luaupage: the name {name:?} {reason}"),
            Self::Header { line, reason } => write!(f, "luaupage: the header line {line:?} {reason}"),
            Self::Unsupported { what } => write!(f, "luaupage: the writer has no layout for {what}"),
            Self::Spans { key, rows, spanned } => {
                write!(f, "luaupage: {key}'s element spans cover {spanned} rows of {rows}")
            }
            Self::EmptyElement { element, key } => {
                write!(
                    f,
                    "luaupage: element {element} has no rows in {key}; leave it out of {key}'s spans"
                )
            }
            Self::NotRows { key } => write!(f, "luaupage: the pageable key {key} isn't a list of numeric rows"),
            Self::ElementTooLarge {
                element,
                key,
                bytes,
                cap,
            } => write!(
                f,
                "luaupage: element {element} of {key} needs a page of {bytes} bytes alone, above the cap {cap}"
            ),
            Self::ModuleTooLarge { module, bytes, cap } => {
                write!(
                    f,
                    "luaupage: module {module} is {bytes} bytes with every row list paged, above the cap {cap}"
                )
            }
            Self::Read { line, column, problem } => write!(f, "luaupage: line {line}, column {column}: {problem}"),
            Self::Resolve { module, problem } => write!(f, "luaupage: in {module}: {problem}"),
            Self::InModule { module, source } => write!(f, "{source} (in {module})"),
            Self::Io { path, source } => write!(f, "luaupage: {}: {source}", path.display()),
        }
    }
}

impl fmt::Display for ReadProblem {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::UnexpectedChar(c) => write!(f, "unexpected character {c:?}"),
            Self::Unterminated(what) => write!(f, "unterminated {what}"),
            Self::BadEscape => write!(f, "a string escape outside the subset"),
            Self::BadNumber(text) => write!(f, "the number {text:?} doesn't parse"),
            Self::Expected { expected, found } => write!(f, "expected {expected}, found {found}"),
            Self::MixedTable => write!(f, "a table with both positional and keyed fields"),
            Self::DuplicateKey(key) => write!(f, "the key {key:?} is given twice"),
            Self::UnknownCall(name) => write!(f, "a call to {name}, which is neither require nor the join"),
            Self::UnknownFunction => write!(f, "a local function other than the paging join"),
            Self::UntypedLocal(name) => write!(f, "the local {name} isn't typed by the type exported before it"),
            Self::SliceOutsideJoin => write!(f, "a page slice outside a join"),
            Self::UnknownSource => write!(f, "a type statement other than the rebasing join's source"),
        }
    }
}

impl fmt::Display for ResolveProblem {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::UnknownLocal(name) => write!(f, "no local {name}"),
            Self::RequirePath(path) => write!(f, "the require path {path:?} isn't ./<Name>"),
            Self::Cycle(path) => write!(f, "{path} requires itself"),
            Self::Slice { local, key } => write!(f, "{local}.{key} isn't a list"),
            Self::SliceTaken { local, key } => write!(f, "{local}.{key} is joined twice"),
            Self::Rejoin(why) => write!(f, "the rebasing join: {why}"),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Number(e) => Some(e),
            Self::InModule { source, .. } => Some(source.as_ref()),
            Self::Io { source, .. } => Some(source),
            _ => None,
        }
    }
}

impl From<GeomError> for Error {
    fn from(e: GeomError) -> Self {
        Self::Number(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, Error>;
