//! `production.cross.main` (layer 1, package PR3): the archive's cross members, each trimmed along its line to the
//! faces of the rings its ends stand in (`_cross_members`, `seoul_production_rigtable.py:119`), and their rows.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{CROSS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::rings::ring_ids;

/// `production.cross.main`.
pub fn cross_id() -> Result<NodeId, ProductionError> {
    ids::production(CROSS, MAIN)
}

/// The cross members' rows.
pub fn build_cross(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(CROSS)
}

/// `production.cross.main`: every ring, then the archive's cross members.
pub fn cross_node(ctx: &NodeCtx, rings: &[String], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).nodes(&ring_ids(rings)?)?.sources(sources);
    element_node(ctx, CROSS, MAIN, inputs, build_cross)
}
