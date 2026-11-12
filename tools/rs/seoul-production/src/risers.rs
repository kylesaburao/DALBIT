//! `production.riser.<n>` and `production.risers.all` (layer 1, package PR1, `seoul_production_risers.py`): each
//! compound's service riser, placed clear of its `compound-floor` keep-outs, and their list, which the Stadium's
//! openings and Below read. The `Compounds` rows (`CompoundRow`) are PR1's pure assembly over the compound index and
//! this list; no node exports them.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::RiserBox;

use crate::compound_index::compound_index_id;
use crate::compounds::floor::compound_floor_id;
use crate::error::ProductionError;
use crate::names::ids::{self, ALL};
use crate::names::kinds::{Layer, RISER, RISERS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `production.riser.<n>`.
pub fn riser_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(RISER, &ids::number_key(n))
}

/// `production.risers.all`.
pub fn risers_id() -> Result<NodeId, ProductionError> {
    ids::production(RISERS, ALL)
}

/// A riser's build.
pub fn build_riser(_inputs: &BuildInputs) -> BuildResult<RiserBox> {
    unported(RISER)
}

/// The list's build: every riser by compound.
pub fn build_risers(_inputs: &BuildInputs) -> BuildResult<Vec<RiserBox>> {
    unported(RISERS)
}

/// `production.riser.<n>`: the compound index, the compound's floor, then the archive objects it reads (the shaft,
/// the buried cable route, the stage).
pub fn riser_node(ctx: &NodeCtx, n: u32, archive: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&compound_index_id()?)?
        .node(&compound_floor_id(n)?)?
        .sources(archive);
    element_node(ctx, RISER, &ids::number_key(n), inputs, build_riser)
}

/// `production.risers.all`: every compound's riser, in order.
pub fn risers_node(ctx: &NodeCtx, compounds: &[u32]) -> Result<Node, ProductionError> {
    let ids = compounds.iter().map(|&n| riser_id(n)).collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Interface).nodes(&ids)?;
    element_node(ctx, RISERS, ALL, inputs, build_risers)
}
