//! `production.compound_index.main` (layer 1, package PR1): each compound member (every `PRODUCTION_ROLES` object) with
//! its compound, the plinth nearest it, and the plan y its compound moves by (`COMPOUND_SHIFT_Y`): the one pass that
//! replaces the Python's `_role` and `_by_compound` re-scans (`seoul_production.py:436-465`).

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::CompoundIndex;

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{COMPOUND_INDEX, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `production.compound_index.main`.
pub fn compound_index_id() -> Result<NodeId, ProductionError> {
    ids::production(COMPOUND_INDEX, MAIN)
}

/// The index's build.
pub fn build_compound_index(_inputs: &BuildInputs) -> BuildResult<CompoundIndex> {
    unported(COMPOUND_INDEX)
}

/// `production.compound_index.main`: the archive objects it reads (the plinths and every compound member).
pub fn compound_index_node(ctx: &NodeCtx, objects: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).sources(objects);
    element_node(ctx, COMPOUND_INDEX, MAIN, inputs, build_compound_index)
}
