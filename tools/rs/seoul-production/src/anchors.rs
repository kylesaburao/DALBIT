//! `production.anchors.main` (layer 5, package PR6): the laser rig's anchors (`_anchors`,
//! `seoul_production_client.py:175`), the ring gaps cut at the cross members and the hangers.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::Anchors;

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN, stadium};
use crate::names::kinds::{ANCHORS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::cross::cross_id;
use crate::rig::hangers::hangers_id;
use crate::rig::rings::ring_ids;
use crate::show::spots::spots_id;

/// `production.anchors.main`.
pub fn anchors_id() -> Result<NodeId, ProductionError> {
    ids::production(ANCHORS, MAIN)
}

/// The anchors' build.
pub fn build_anchors(_inputs: &BuildInputs) -> BuildResult<Anchors> {
    unported(ANCHORS)
}

/// `production.anchors.main`: every ring, the cross members, the hangers, the spots, the Stadium's interfaces, then
/// the source items it reads (Kit's rig and travel).
pub fn anchors_node(ctx: &NodeCtx, rings: &[String], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Show)
        .nodes(&ring_ids(rings)?)?
        .node(&cross_id()?)?
        .node(&hangers_id()?)?
        .node(&spots_id()?)?
        .node(&ids::stadium_main(stadium::INTERFACES)?)?
        .sources(sources);
    element_node(ctx, ANCHORS, MAIN, inputs, build_anchors)
}
