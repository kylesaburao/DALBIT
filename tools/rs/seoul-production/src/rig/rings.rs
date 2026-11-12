//! `production.ring.<ring id>` (layer 1, package PR3): a ring thickened (an archive ring) or added (a house ring), its
//! Segments the least that keep its chords' sag within `RING_SAG_SHARE` of the narrowest band (`_rings`,
//! `seoul_production_rigtable.py:96`), its band pieces' rows and its `stadium-rig-ring` keep-outs.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::peers::RigRing;

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{Layer, RING};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `production.ring.<ring id>`.
pub fn ring_id(ring: &str) -> Result<NodeId, ProductionError> {
    ids::production(RING, ring)
}

/// The ids of every ring node, in order.
pub fn ring_ids(rings: &[String]) -> Result<Vec<NodeId>, ProductionError> {
    rings.iter().map(|r| ring_id(r)).collect()
}

/// A ring's build.
pub fn build_ring(_inputs: &BuildInputs) -> BuildResult<RigRing> {
    unported(RING)
}

/// `production.ring.<ring id>`: the source items it reads (the archive rings, for the sag limit and the house rings'
/// section).
pub fn ring_node(ctx: &NodeCtx, ring: &str, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).sources(sources);
    element_node(ctx, RING, ring, inputs, build_ring)
}
