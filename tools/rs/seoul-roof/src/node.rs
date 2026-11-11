//! Making a Roof node: [`NodeCtx`] (the crate's code fingerprint), [`Inputs`] (a node's inputs in order, each linked
//! across the layers by [`ids::link`]) and [`element_node`], which wraps a kind's typed build in a graph node keyed by
//! its kind and key. The build is a closure: a per-key kind's captures its key or spec (the section, tower, lobe, bay
//! or rib it builds) and passes it to the kind's build function. A kind's params fingerprint is its kind and key: what
//! the closure captures is the key or its declared inputs (a spec's tiles and reads, the peers' page), the datum
//! constants it reads are code (the code hash covers them), and every other value it reads is an input (a Kit field,
//! an archive object, another node).

use cache::{Fingerprint, FingerprintBuilder};
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, SourceId};
use serde::Serialize;

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::Layer;

/// The domain of a Roof node's params fingerprint.
pub const PARAMS_DOMAIN: &str = "seoul.roof.params";
/// The code hash of this crate's sources, the workspace crates it builds on and the workspace's `Cargo.lock`, in hex
/// (made by `build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");

/// A kind's build result: a [`RoofError`] converts into its error, and so does a missing or undeclared input.
pub type BuildResult<F, L = ()> = Result<ElementOut<F, L>, BuildError>;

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

/// A node's inputs in declared order, read from a node of `layer`.
#[derive(Clone, Debug)]
pub struct Inputs {
    layer: Layer,
    list: Vec<InputId>,
}

impl Inputs {
    /// No inputs yet, for a node of `layer`.
    #[must_use]
    pub fn new(layer: Layer) -> Self {
        Self {
            layer,
            list: Vec::new(),
        }
    }

    /// Adds node `id`'s output ([`ids::link`]).
    pub fn node(mut self, id: &NodeId) -> Result<Self, RoofError> {
        self.list.push(ids::link(self.layer, id)?);
        Ok(self)
    }

    /// Adds each node's output, in order.
    pub fn nodes<'a>(mut self, list: impl IntoIterator<Item = &'a NodeId>) -> Result<Self, RoofError> {
        for id in list {
            self = self.node(id)?;
        }
        Ok(self)
    }

    /// Adds each source item, in order.
    #[must_use]
    pub fn sources(mut self, list: &[SourceId]) -> Self {
        self.list.extend(list.iter().map(|s| InputId::Source(s.clone())));
        self
    }

    /// The inputs.
    #[must_use]
    pub fn finish(self) -> Vec<InputId> {
        self.list
    }
}

/// The node `seoul.roof.<kind>.<key>` running `build`, its output encoded for the graph. `build` is pure, reading only
/// its declared inputs and what it captured (the key's own values).
pub fn element_node<F, L>(
    ctx: &NodeCtx,
    kind: &'static str,
    key: &str,
    inputs: Inputs,
    build: impl Fn(&BuildInputs) -> BuildResult<F, L> + Send + Sync + 'static,
) -> Result<Node, RoofError>
where
    F: Serialize + 'static,
    L: Serialize + 'static,
{
    let id = ids::roof(kind, key)?;
    let params = FingerprintBuilder::new(PARAMS_DOMAIN).str(kind).str(key).finish();
    Ok(Node::new(id, kind, ctx.code, params, inputs.finish(), move |i| {
        Ok(graph::encode(&build(i)?)?)
    }))
}

/// The build of a kind its package hasn't filled: [`RoofError::Unported`].
pub fn unported<F, L>(kind: &'static str) -> BuildResult<F, L> {
    Err(RoofError::Unported(kind).into())
}
