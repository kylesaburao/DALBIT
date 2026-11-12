//! The crate's one error type.

use std::fmt;

/// What went wrong.
#[derive(Debug)]
pub enum TowersError {
    /// A rule the Python raises a `ValueError` for (a form that doesn't settle, a ray that misses, an edge of zero
    /// length), with the Python module's message; or a datum value that can't be read.
    Value(String),
    /// Reading the archive or a fact failed.
    Seoul(seoul_core::SeoulError),
    /// Reading Kit failed.
    Kit(kit::KitError),
    /// The tower kit's evaluator or its Kit values failed.
    TowerKit(seoul_towerkit::TowerKitError),
    /// A graph id or an encoding failed.
    Graph(String),
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, TowersError>;

impl TowersError {
    /// A [`TowersError::Value`] with this message.
    pub fn value(message: impl Into<String>) -> Self {
        Self::Value(message.into())
    }
}

impl fmt::Display for TowersError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Value(message) | Self::Graph(message) => f.write_str(message),
            Self::Seoul(e) => write!(f, "{e}"),
            Self::Kit(e) => write!(f, "{e}"),
            Self::TowerKit(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for TowersError {}

impl From<seoul_core::SeoulError> for TowersError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Seoul(e)
    }
}

impl From<kit::KitError> for TowersError {
    fn from(e: kit::KitError) -> Self {
        Self::Kit(e)
    }
}

impl From<seoul_towerkit::TowerKitError> for TowersError {
    fn from(e: seoul_towerkit::TowerKitError) -> Self {
        Self::TowerKit(e)
    }
}

impl From<datum::DatumError> for TowersError {
    fn from(e: datum::DatumError) -> Self {
        Self::Value(e.to_string())
    }
}

impl From<graph::GraphError> for TowersError {
    fn from(e: graph::GraphError) -> Self {
        Self::Graph(e.to_string())
    }
}

impl From<graph::CodecError> for TowersError {
    fn from(e: graph::CodecError) -> Self {
        Self::Graph(e.to_string())
    }
}

impl From<TowersError> for graph::BuildError {
    fn from(e: TowersError) -> Self {
        Self::failed(e.to_string())
    }
}
