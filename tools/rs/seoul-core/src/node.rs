//! Making a section's element nodes, shared by every Seoul section crate: [`ElementOut`] (every node's output),
//! [`SectionLayer`] (a section's layers, how it finds the layer a node runs in and its error), [`link`] (how one node
//! reads another across the layers), [`Inputs`] (a node's inputs in declared order, each linked by [`link`]) and
//! [`element_node`], which wraps a kind's typed build in a graph node keyed by its section, kind and key.
//!
//! The build is a closure: a per-key kind's captures its key or spec and passes it to the kind's build function. A
//! kind's params fingerprint is its kind and key: what the closure captures is the key or its declared inputs, the
//! datum constants it reads are code (the section's code hash covers them), and every other value it reads is an
//! input (a Kit field, an archive object, another node).

use std::fmt;

use cache::{Fingerprint, FingerprintBuilder};
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, SourceId};
use keepout::KeepOut;
use serde::{Deserialize, Serialize};

use crate::element::{ElementId, ElementRows, TOOL};
use crate::error::SeoulError;

/// The last segment of a section's params fingerprint domain, `seoul.<section>.params`.
pub const PARAMS: &str = "params";

/// One node's output, immutable and shared through the graph: its rows, the keep-outs it reserves, the facts it
/// exports to other nodes and sections, and the layout facts its own checks read.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ElementOut<F, L = ()> {
    /// Its rows, element-local (empty for a node that places no part).
    pub rows: ElementRows,
    /// The keep-outs it reserves.
    pub keep_outs: Vec<KeepOut>,
    /// The facts it exports.
    pub facts: F,
    /// The layout facts its checks read (`()` when they read none beyond the rows).
    pub layout: L,
}

/// A kind's build result: the section's error converts into its error, and so does a missing or undeclared input.
pub type BuildResult<F, L = ()> = Result<ElementOut<F, L>, BuildError>;

/// A section's layers, in run order (one graph per layer): a node's input from an earlier layer enters its graph as a
/// source item of the same id text.
pub trait SectionLayer: Copy + Ord + fmt::Debug {
    /// The section segment of the section's node ids (`seoul.<section>.<kind>.<key>`).
    const SECTION: &'static str;
    /// The section's error.
    type Error: From<SeoulError>;

    /// The layer the node `id` runs in; `None` for a node built in the reader's own layer (a keep-out tile).
    fn producer_layer(id: &NodeId) -> Result<Option<Self>, Self::Error>;

    /// The error for a node of layer `reader` reading `input`, a node of the later layer `layer`.
    fn later_layer(reader: Self, input: &NodeId, layer: Self) -> Self::Error;
}

/// What a section's nodes share: its code fingerprint (the hash of the section crate's sources and those it builds on).
pub trait NodeCode {
    /// The code fingerprint.
    fn code(&self) -> Fingerprint;
}

impl NodeCode for Fingerprint {
    fn code(&self) -> Fingerprint {
        *self
    }
}

/// How a node of layer `reader` reads `id`: a node input in its own layer (or where the producer has no layer), a
/// source item of the same id text from an earlier layer (the binary adds it with the producer's output hash as its
/// fingerprint), and the section's error from a later layer.
pub fn link<S: SectionLayer>(reader: S, id: &NodeId) -> Result<InputId, S::Error> {
    match S::producer_layer(id)? {
        None => Ok(InputId::Node(id.clone())),
        Some(layer) if layer == reader => Ok(InputId::Node(id.clone())),
        Some(layer) if layer < reader => Ok(InputId::Source(SourceId::new(id.as_str()).map_err(|e| {
            SeoulError::Element {
                id: id.to_string(),
                reason: e.to_string(),
            }
        })?)),
        Some(layer) => Err(S::later_layer(reader, id, layer)),
    }
}

/// A node's inputs in declared order, read from a node of a layer of `S`.
#[derive(Clone, Debug)]
pub struct Inputs<S> {
    layer: S,
    list: Vec<InputId>,
}

impl<S: SectionLayer> Inputs<S> {
    /// No inputs yet, for a node of `layer`.
    #[must_use]
    pub fn new(layer: S) -> Self {
        Self {
            layer,
            list: Vec::new(),
        }
    }

    /// Adds node `id`'s output ([`link`]).
    pub fn node(mut self, id: &NodeId) -> Result<Self, S::Error> {
        self.list.push(link(self.layer, id)?);
        Ok(self)
    }

    /// Adds each node's output, in order.
    pub fn nodes<'a>(mut self, list: impl IntoIterator<Item = &'a NodeId>) -> Result<Self, S::Error> {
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

    /// Adds the swatch source of each finish key, once each, tones removed ([`crate::finishes::finish_inputs`]); the
    /// build reads them back with [`crate::finishes::FinishSet::from_inputs`].
    pub fn finishes<'a>(
        self,
        keys: impl IntoIterator<Item = &'a crate::finishes::FinishKey>,
    ) -> Result<Self, S::Error> {
        let ids = crate::finishes::finish_inputs(keys)?;
        Ok(self.sources(&ids))
    }

    /// The inputs.
    #[must_use]
    pub fn finish(self) -> Vec<InputId> {
        self.list
    }
}

/// The domain of a section's params fingerprint, `seoul.<section>.params`.
#[must_use]
pub fn params_domain(section: &str) -> String {
    format!("{TOOL}.{section}.{PARAMS}")
}

/// The node `seoul.<section>.<kind>.<key>` (the section `S`'s) running `build`, its output encoded for the graph, its
/// code fingerprint `ctx`'s and its params fingerprint its kind and key. `build` is pure, reading only its declared
/// inputs and what it captured (the key's own values).
pub fn element_node<S, F, L>(
    ctx: &impl NodeCode,
    kind: &'static str,
    key: &str,
    inputs: Inputs<S>,
    build: impl Fn(&BuildInputs) -> BuildResult<F, L> + Send + Sync + 'static,
) -> Result<Node, S::Error>
where
    S: SectionLayer,
    F: Serialize + 'static,
    L: Serialize + 'static,
{
    let id = ElementId::of(S::SECTION, kind, key)?.node_id().clone();
    let params = FingerprintBuilder::new(&params_domain(S::SECTION))
        .str(kind)
        .str(key)
        .finish();
    Ok(Node::new(id, kind, ctx.code(), params, inputs.finish(), move |i| {
        Ok(graph::encode(&build(i)?)?)
    }))
}
