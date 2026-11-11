//! The crate's one error type.

use std::fmt;

use seoul_core::SeoulError;

/// What went wrong.
#[derive(Debug)]
pub enum ProductionError {
    /// The archive, the frames or a source id (seoul-core).
    Seoul(SeoulError),
    /// A node id that doesn't form.
    Graph(graph::GraphError),
    /// The code hash isn't a fingerprint.
    Cache(cache::CacheError),
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, ProductionError>;

impl fmt::Display for ProductionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Seoul(e) => write!(f, "seoul-production: {e}"),
            Self::Graph(e) => write!(f, "seoul-production: {e}"),
            Self::Cache(e) => write!(f, "seoul-production: the code hash: {e}"),
        }
    }
}

impl std::error::Error for ProductionError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Seoul(e) => Some(e),
            Self::Graph(e) => Some(e),
            Self::Cache(e) => Some(e),
        }
    }
}

impl From<SeoulError> for ProductionError {
    fn from(e: SeoulError) -> Self {
        Self::Seoul(e)
    }
}

impl From<graph::GraphError> for ProductionError {
    fn from(e: graph::GraphError) -> Self {
        Self::Graph(e)
    }
}

impl From<cache::CacheError> for ProductionError {
    fn from(e: cache::CacheError) -> Self {
        Self::Cache(e)
    }
}
