//! [`GraphError`]: what building, validating or running a graph can fail with.

use std::fmt;
use std::io;

use cache::CacheError;

use crate::id::{InputId, NodeId, SourceId};
use crate::node::BuildError;

/// A graph or run failure.
#[derive(Debug)]
pub enum GraphError {
    /// Text that isn't a valid id or prefix.
    BadId {
        /// What it was meant to be (`"node id"`, `"source id"`, `"prefix"`).
        what: &'static str,
        /// The text.
        text: String,
        /// What is wrong with it.
        reason: &'static str,
    },
    /// A node id added twice.
    DuplicateNode(NodeId),
    /// A source id added twice.
    DuplicateSource(SourceId),
    /// Inputs no node or source provides, each with the node that reads it, sorted.
    MissingInputs(Vec<(NodeId, InputId)>),
    /// A cycle: every node on it in input order (each reads the next, the last reads the first), starting at its
    /// smallest id.
    Cycle(Vec<NodeId>),
    /// `select_element` with an id the graph doesn't hold.
    UnknownElement(NodeId),
    /// `select_only` with a prefix that matches no node.
    EmptySelection(String),
    /// No workers to run on: the count asked for, and the pool's size.
    NoWorkers {
        /// Workers asked for.
        asked: usize,
        /// The pool's size.
        pool: usize,
    },
    /// The machine pool failed (taking or releasing slots).
    Pool(io::Error),
    /// The cache failed.
    Cache(CacheError),
    /// Every worker stopped while builds were still owed (a worker's channel or lock broke).
    WorkersLost,
    /// Nodes the run never evaluated though nothing failed (a broken invariant, reported rather than hidden).
    Unevaluated(Vec<NodeId>),
    /// Node builds failed: every error, in id order.
    Build(Vec<(NodeId, BuildError)>),
}

impl fmt::Display for GraphError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::BadId { what, text, reason } => write!(f, "graph: bad {what} {text:?}: {reason}"),
            Self::DuplicateNode(id) => write!(f, "graph: node {id} added twice"),
            Self::DuplicateSource(id) => write!(f, "graph: source {id} added twice"),
            Self::MissingInputs(missing) => {
                write!(f, "graph: missing inputs:")?;
                for (node, input) in missing {
                    write!(f, " {node} reads {input};")?;
                }
                Ok(())
            }
            Self::Cycle(nodes) => {
                let names: Vec<&str> = nodes.iter().map(NodeId::as_str).collect();
                write!(
                    f,
                    "graph: cycle: {} -> {}",
                    names.join(" -> "),
                    names.first().unwrap_or(&"")
                )
            }
            Self::UnknownElement(id) => write!(f, "graph: no element {id}"),
            Self::EmptySelection(prefix) => write!(f, "graph: no node under {prefix:?}"),
            Self::NoWorkers { asked, pool } => write!(f, "graph: no workers ({asked} asked, pool of {pool})"),
            Self::Pool(error) => write!(f, "graph: machine pool: {error}"),
            Self::Cache(error) => write!(f, "graph: {error}"),
            Self::WorkersLost => write!(f, "graph: every worker stopped with builds owed"),
            Self::Unevaluated(ids) => {
                let names: Vec<&str> = ids.iter().map(NodeId::as_str).collect();
                write!(f, "graph: nodes never evaluated: {}", names.join(", "))
            }
            Self::Build(errors) => {
                write!(f, "graph: {} node builds failed:", errors.len())?;
                for (id, error) in errors {
                    write!(f, " {id}: {error};")?;
                }
                Ok(())
            }
        }
    }
}

impl std::error::Error for GraphError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Pool(error) => Some(error),
            Self::Cache(error) => Some(error),
            _ => None,
        }
    }
}

impl From<CacheError> for GraphError {
    fn from(error: CacheError) -> Self {
        Self::Cache(error)
    }
}
