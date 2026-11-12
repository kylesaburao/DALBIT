//! Making a Stadium node: [`NodeCtx`] (the crate's code fingerprint, [`CODE_HASH`]), [`Inputs`] (a node's inputs in
//! order, each linked across the Stadium's layers by [`link`](crate::names::ids::link)) and [`element_node`], which
//! wraps a kind's typed build in a graph node keyed by its kind and key. Their home is `seoul_core::node`; the
//! Stadium's [`Layer`] is its `SectionLayer` (`names::ids`), so its nodes are `seoul.stadium.<kind>.<key>` and their
//! errors [`StadiumError`]s.

use cache::Fingerprint;
use seoul_core::node::NodeCode;

use crate::error::StadiumError;
use crate::names::kinds::Layer;

pub use crate::nodes::CODE_HASH;
pub use seoul_core::node::{BuildResult, element_node};

/// A Stadium node's inputs in declared order, read from a node of a Stadium [`Layer`].
pub type Inputs = seoul_core::node::Inputs<Layer>;

/// What every Stadium node shares.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct NodeCtx {
    /// The code fingerprint ([`CODE_HASH`]).
    pub code: Fingerprint,
}

impl NodeCtx {
    /// The context with this crate's code hash.
    pub fn new() -> Result<Self, StadiumError> {
        Ok(Self {
            code: Fingerprint::from_hex(CODE_HASH)?,
        })
    }
}

impl NodeCode for NodeCtx {
    fn code(&self) -> Fingerprint {
        self.code
    }
}

/// The build of a kind its package hasn't filled: [`StadiumError::Unported`].
pub fn unported<F, L>(kind: &'static str) -> BuildResult<F, L> {
    Err(StadiumError::Unported(kind).into())
}
