//! [`DatumError`]: what reading the Plan values, deriving a value or making a source item can fail with.

use std::fmt;

use graph::{CodecError, GraphError};
use kit::KitError;

/// A datum failure.
#[derive(Debug)]
pub enum DatumError {
    /// Kit (and the Plan module through it) couldn't be read, or a Plan lookup failed.
    Kit(KitError),
    /// A value context_plan.py reads from `P` that Plan.luau has no top-level number for.
    PlanMissing {
        /// The Plan name.
        name: String,
    },
    /// A tower name `TOWERS` doesn't hold (`BY[name]`).
    UnknownTower {
        /// The name.
        name: String,
    },
    /// A list a derivation takes an end of is empty (the Python would raise an IndexError).
    EmptyList {
        /// The list, as `<design>.<key>`.
        what: &'static str,
    },
    /// A source item's value that couldn't be encoded.
    Codec(CodecError),
    /// A source id that isn't valid, or a source added to a graph twice.
    Graph(GraphError),
    /// A value [`crate::flatten`] can't write as lines.
    Flatten(String),
}

impl fmt::Display for DatumError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Kit(e) => write!(f, "datum: reading Kit: {e}"),
            Self::PlanMissing { name } => write!(f, "datum: Plan.luau has no top-level number {name}"),
            Self::UnknownTower { name } => write!(f, "datum: no tower named {name} in TOWERS"),
            Self::EmptyList { what } => write!(f, "datum: {what} is empty"),
            Self::Codec(e) => write!(f, "datum: encoding a source value: {e}"),
            Self::Graph(e) => write!(f, "datum: {e}"),
            Self::Flatten(reason) => write!(f, "datum: flattening a value: {reason}"),
        }
    }
}

impl std::error::Error for DatumError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Kit(e) => Some(e),
            Self::Graph(e) => Some(e),
            _ => None,
        }
    }
}

impl From<KitError> for DatumError {
    fn from(e: KitError) -> Self {
        Self::Kit(e)
    }
}

impl From<GraphError> for DatumError {
    fn from(e: GraphError) -> Self {
        Self::Graph(e)
    }
}

impl From<CodecError> for DatumError {
    fn from(e: CodecError) -> Self {
        Self::Codec(e)
    }
}
