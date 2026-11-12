//! The crate's one error type; a node's build maps it to `graph::BuildError::Failed` with its text.

use std::fmt;

use graph::NodeId;
use seoul_core::SeoulError;

use crate::names::kinds::Layer;

/// What went wrong.
#[derive(Debug)]
pub enum ProductionError {
    /// The archive, the frames or a source id (seoul-core).
    Seoul(SeoulError),
    /// A node id that doesn't form.
    Graph(graph::GraphError),
    /// The code hash isn't a fingerprint.
    Cache(cache::CacheError),
    /// A keep-out class or keep-out failed.
    KeepOut(keepout::KeepOutError),
    /// A node kind whose build isn't ported yet: its kind.
    Unported(&'static str),
    /// A name or id that isn't well formed, or that the tables don't hold.
    Name(String),
    /// A node reading a node of a later layer.
    Layer {
        /// The reader's layer.
        reader: Layer,
        /// The input.
        input: NodeId,
        /// The input's layer.
        layer: Layer,
    },
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, ProductionError>;

impl fmt::Display for ProductionError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Seoul(e) => write!(f, "seoul-production: {e}"),
            Self::Graph(e) => write!(f, "seoul-production: {e}"),
            Self::Cache(e) => write!(f, "seoul-production: the code hash: {e}"),
            Self::KeepOut(e) => write!(f, "seoul-production: keep-out: {e}"),
            Self::Unported(kind) => {
                write!(f, "production.{kind}: unported (its package hasn't filled its build)")
            }
            Self::Name(reason) => write!(f, "seoul-production: {reason}"),
            Self::Layer { reader, input, layer } => {
                write!(
                    f,
                    "seoul-production: a {reader:?} node can't read {input}, a {layer:?} node"
                )
            }
        }
    }
}

impl std::error::Error for ProductionError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Seoul(e) => Some(e),
            Self::Graph(e) => Some(e),
            Self::Cache(e) => Some(e),
            Self::KeepOut(e) => Some(e),
            Self::Unported(_) | Self::Name(_) | Self::Layer { .. } => None,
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

impl From<keepout::KeepOutError> for ProductionError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<ProductionError> for graph::BuildError {
    fn from(e: ProductionError) -> Self {
        Self::Failed(e.to_string())
    }
}
