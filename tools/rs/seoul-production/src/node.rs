//! Making a Production node: [`NodeCtx`] (the crate's code fingerprint), [`Inputs`] (a node's inputs in order, each
//! linked across the shared layers by [`link`](crate::names::ids::link)) and [`element_node`], which wraps a kind's
//! typed build in a graph node keyed by its kind and key. Their home is `seoul_core::node`; Production's [`Layer`] is
//! its `SectionLayer` (`names::ids`), so its nodes are `seoul.production.<kind>.<key>` and their errors
//! [`ProductionError`]s.

use cache::Fingerprint;
use seoul_core::node::NodeCode;

use crate::error::ProductionError;
use crate::names::kinds::Layer;

pub use seoul_core::node::{BuildResult, ElementOut, element_node};

/// A Production node's inputs in declared order, read from a node of a Production [`Layer`].
pub type Inputs = seoul_core::node::Inputs<Layer>;

/// What every Production node shares.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct NodeCtx {
    /// The code fingerprint ([`crate::CODE_HASH`]).
    pub code: Fingerprint,
}

impl NodeCtx {
    /// The context with this crate's code hash.
    pub fn new() -> Result<Self, ProductionError> {
        Ok(Self {
            code: Fingerprint::from_hex(crate::CODE_HASH)?,
        })
    }
}

impl NodeCode for NodeCtx {
    fn code(&self) -> Fingerprint {
        self.code
    }
}

/// The build of a kind its package hasn't filled: [`ProductionError::Unported`].
pub fn unported<F, L>(kind: &'static str) -> BuildResult<F, L> {
    Err(ProductionError::Unported(kind).into())
}
