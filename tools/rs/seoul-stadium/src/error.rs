//! The crate's error for the element nodes, [`StadiumError`]; a node's build maps it to `graph::BuildError::Failed`
//! with its text. (`crate::joints`' assignment keeps its own `JointsError`.)

use std::fmt;

use graph::NodeId;

use crate::names::kinds::Layer;

/// What went wrong.
#[derive(Debug)]
pub enum StadiumError {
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
    /// seoul-core failed.
    Core(seoul_core::SeoulError),
    /// A keep-out failed.
    KeepOut(keepout::KeepOutError),
    /// The graph refused a node.
    Graph(graph::GraphError),
    /// The code hash didn't parse.
    Cache(cache::CacheError),
    /// The existing `stadium.joints.all` node's constructor failed.
    Build(graph::BuildError),
}

impl fmt::Display for StadiumError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unported(kind) => write!(f, "stadium.{kind}: unported (its package hasn't filled its build)"),
            Self::Name(reason) => f.write_str(reason),
            Self::Layer { reader, input, layer } => {
                write!(f, "a {reader:?} node can't read {input}, a {layer:?} node")
            }
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::KeepOut(e) => write!(f, "keep-out: {e}"),
            Self::Graph(e) => write!(f, "graph: {e}"),
            Self::Cache(e) => write!(f, "cache: {e}"),
            Self::Build(e) => write!(f, "build: {e}"),
        }
    }
}

impl std::error::Error for StadiumError {}

impl From<seoul_core::SeoulError> for StadiumError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<keepout::KeepOutError> for StadiumError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<graph::GraphError> for StadiumError {
    fn from(e: graph::GraphError) -> Self {
        Self::Graph(e)
    }
}

impl From<cache::CacheError> for StadiumError {
    fn from(e: cache::CacheError) -> Self {
        Self::Cache(e)
    }
}

impl From<graph::BuildError> for StadiumError {
    fn from(e: graph::BuildError) -> Self {
        Self::Build(e)
    }
}

impl From<StadiumError> for graph::BuildError {
    fn from(e: StadiumError) -> Self {
        Self::Failed(e.to_string())
    }
}
