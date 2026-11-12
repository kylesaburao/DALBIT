//! The crate's one error type, [`SiteError`]; a node's build maps it to `graph::BuildError::Failed` with its text.

use std::fmt;

use graph::NodeId;

use crate::names::kinds::Layer;

/// What went wrong.
#[derive(Debug)]
pub enum SiteError {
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
    /// A committed page doesn't hold what the Site reads from it: the page and why.
    Page {
        /// The page module.
        page: String,
        /// Why.
        reason: String,
    },
    /// seoul-core failed.
    Core(seoul_core::SeoulError),
    /// A page couldn't be read.
    Luau(luaupage::Error),
    /// A keep-out failed.
    KeepOut(keepout::KeepOutError),
    /// The graph refused a node.
    Graph(graph::GraphError),
    /// The code hash didn't parse.
    Cache(cache::CacheError),
    /// A plan polygon was degenerate.
    Poly(poly::PolyError),
    /// A check id, element id, outcome or tier table was refused (`checks`).
    Check(checks::Error),
    /// The checks' grid refused a box (`spatial`).
    Spatial(spatial::SpatialError),
}

impl fmt::Display for SiteError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unported(kind) => write!(f, "site.{kind}: unported (its package hasn't filled its build)"),
            Self::Name(reason) => f.write_str(reason),
            Self::Layer { reader, input, layer } => {
                write!(f, "a {reader:?} node can't read {input}, a {layer:?} node")
            }
            Self::Page { page, reason } => write!(f, "{page}: {reason}"),
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::Luau(e) => write!(f, "luaupage: {e}"),
            Self::KeepOut(e) => write!(f, "keep-out: {e}"),
            Self::Graph(e) => write!(f, "graph: {e}"),
            Self::Cache(e) => write!(f, "cache: {e}"),
            Self::Poly(e) => write!(f, "poly: {e}"),
            Self::Check(e) => write!(f, "checks: {e}"),
            Self::Spatial(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for SiteError {}

impl From<seoul_core::SeoulError> for SiteError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<luaupage::Error> for SiteError {
    fn from(e: luaupage::Error) -> Self {
        Self::Luau(e)
    }
}

impl From<keepout::KeepOutError> for SiteError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<graph::GraphError> for SiteError {
    fn from(e: graph::GraphError) -> Self {
        Self::Graph(e)
    }
}

impl From<cache::CacheError> for SiteError {
    fn from(e: cache::CacheError) -> Self {
        Self::Cache(e)
    }
}

impl From<poly::PolyError> for SiteError {
    fn from(e: poly::PolyError) -> Self {
        Self::Poly(e)
    }
}

impl From<checks::Error> for SiteError {
    fn from(e: checks::Error) -> Self {
        Self::Check(e)
    }
}

impl From<spatial::SpatialError> for SiteError {
    fn from(e: spatial::SpatialError) -> Self {
        Self::Spatial(e)
    }
}

impl From<SiteError> for graph::BuildError {
    fn from(e: SiteError) -> Self {
        Self::Failed(e.to_string())
    }
}
