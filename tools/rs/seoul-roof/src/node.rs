//! Making a Roof node: [`NodeCtx`] (the crate's code fingerprint), [`Inputs`] (a node's inputs in order, each linked
//! across the Roof's layers by [`ids::link`](crate::names::ids::link)) and [`element_node`], which wraps a kind's typed
//! build in a graph node keyed by its kind and key. Their home is `seoul_core::node`, shared by every section crate;
//! the Roof's [`Layer`] is its `SectionLayer` (`names::ids`), so its nodes are `seoul.roof.<kind>.<key>` and their
//! errors [`RoofError`]s.

use cache::Fingerprint;
use seoul_core::node::NodeCode;

use crate::error::RoofError;
use crate::names::kinds::Layer;

pub use seoul_core::node::{BuildResult, element_node};

/// The code hash of this crate's sources, the workspace crates it builds on and the workspace's `Cargo.lock`, in hex
/// (made by `build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");

/// A Roof node's inputs in declared order, read from a node of a Roof [`Layer`].
pub type Inputs = seoul_core::node::Inputs<Layer>;

/// What every Roof node shares.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct NodeCtx {
    /// The code fingerprint ([`CODE_HASH`]).
    pub code: Fingerprint,
}

impl NodeCtx {
    /// The context with this crate's code hash.
    pub fn new() -> Result<Self, RoofError> {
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

/// The build of a kind its package hasn't filled: [`RoofError::Unported`].
pub fn unported<F, L>(kind: &'static str) -> BuildResult<F, L> {
    Err(RoofError::Unported(kind).into())
}
