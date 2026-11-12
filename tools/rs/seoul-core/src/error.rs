//! The crate's one error type.

use std::fmt;
use std::io;
use std::path::PathBuf;

/// What went wrong.
#[derive(Debug)]
pub enum SeoulError {
    /// A file that couldn't be read.
    Io {
        /// The file.
        path: PathBuf,
        /// The cause.
        source: io::Error,
    },
    /// A JSON text (an archive line or a scene file) that doesn't parse or doesn't have the shape the archive's
    /// schema gives.
    Json {
        /// Where: the file, and the line for an ndjson object.
        place: String,
        /// The cause.
        source: serde_json::Error,
    },
    /// Archive data that parses but breaks a rule (an id twice, a missing constant).
    Archive {
        /// What is wrong.
        reason: String,
    },
    /// A Python constant that can't be read statically.
    Constant {
        /// The constant.
        name: String,
        /// Why.
        reason: String,
    },
    /// A row that breaks the row schema (`docs/detail-notes/seoul/rows.md`), named by where it is.
    Row {
        /// Where: the element or section, the key and the row.
        place: String,
        /// Why.
        reason: String,
    },
    /// An element id that isn't a graph node id, or one given twice.
    Element {
        /// The id text.
        id: String,
        /// Why.
        reason: String,
    },
    /// A page that can't be assembled or decoded.
    Page {
        /// The section.
        section: String,
        /// Why.
        reason: String,
    },
    /// A number that isn't finite or is off the lattice's range.
    Geom(geom::GeomError),
    /// The page writer or reader failed.
    Luau(luaupage::Error),
    /// Kit couldn't give a value.
    Kit(kit::KitError),
    /// The datum (`context_plan.py`'s values) couldn't be loaded or give a value or its source item.
    Datum(datum::DatumError),
    /// The graph's codec failed (an element's output hash).
    Codec(graph::CodecError),
    /// A finish key that isn't one, doesn't resolve or wasn't declared (`finishes`).
    Finish(crate::finishes::FinishError),
    /// The compaction's own invariants failed (`seoul_rows_compact`'s ValueErrors).
    Compact {
        /// The element.
        element: String,
        /// Why.
        reason: String,
    },
    /// A plan outline a helper can't work with (an edge of no length, an outline that doubles back).
    Outline {
        /// What is wrong, named by the helper.
        reason: String,
    },
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, SeoulError>;

impl fmt::Display for SeoulError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { path, source } => write!(f, "seoul-core: {}: {source}", path.display()),
            Self::Json { place, source } => write!(f, "seoul-core: {place}: {source}"),
            Self::Archive { reason } => write!(f, "seoul-core: the archive: {reason}"),
            Self::Constant { name, reason } => write!(f, "seoul-core: the Python constant {name}: {reason}"),
            Self::Row { place, reason } => write!(f, "seoul-core: {place}: {reason}"),
            Self::Element { id, reason } => write!(f, "seoul-core: element {id:?}: {reason}"),
            Self::Page { section, reason } => write!(f, "seoul-core: section {section}: {reason}"),
            Self::Geom(e) => write!(f, "seoul-core: {e}"),
            Self::Luau(e) => write!(f, "seoul-core: {e}"),
            Self::Kit(e) => write!(f, "seoul-core: {e}"),
            Self::Datum(e) => write!(f, "seoul-core: {e}"),
            Self::Codec(e) => write!(f, "seoul-core: {e}"),
            Self::Finish(e) => write!(f, "seoul-core: {e}"),
            Self::Compact { element, reason } => write!(f, "seoul-core: compacting {element}: {reason}"),
            Self::Outline { reason } => write!(f, "seoul-core: {reason}"),
        }
    }
}

impl std::error::Error for SeoulError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } => Some(source),
            Self::Json { source, .. } => Some(source),
            Self::Geom(e) => Some(e),
            Self::Luau(e) => Some(e),
            Self::Kit(e) => Some(e),
            Self::Datum(e) => Some(e),
            Self::Codec(e) => Some(e),
            Self::Finish(e) => Some(e),
            _ => None,
        }
    }
}

impl From<geom::GeomError> for SeoulError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<luaupage::Error> for SeoulError {
    fn from(e: luaupage::Error) -> Self {
        Self::Luau(e)
    }
}

impl From<kit::KitError> for SeoulError {
    fn from(e: kit::KitError) -> Self {
        Self::Kit(e)
    }
}

impl From<datum::DatumError> for SeoulError {
    fn from(e: datum::DatumError) -> Self {
        Self::Datum(e)
    }
}

impl From<graph::CodecError> for SeoulError {
    fn from(e: graph::CodecError) -> Self {
        Self::Codec(e)
    }
}

impl From<crate::finishes::FinishError> for SeoulError {
    fn from(e: crate::finishes::FinishError) -> Self {
        Self::Finish(e)
    }
}

/// A [`SeoulError::Row`].
pub(crate) fn row_error(place: impl Into<String>, reason: impl Into<String>) -> SeoulError {
    SeoulError::Row {
        place: place.into(),
        reason: reason.into(),
    }
}

/// Reads a file whole.
pub(crate) fn read_text(path: &std::path::Path) -> Result<String> {
    std::fs::read_to_string(path).map_err(|source| SeoulError::Io {
        path: path.to_owned(),
        source,
    })
}
