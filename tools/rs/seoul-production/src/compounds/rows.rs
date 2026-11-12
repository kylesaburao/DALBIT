//! `production.compound.<n>` (layer 4, package PR1): a compound's `Compound%02d` Atomic model with its Ground, Fence,
//! Gate, Cabinets, Pylon and Ladder rows, its house ids numbered on from the compounds before it (the Python's
//! section-wide serial as a per-compound prefix sum, `seoul_production_compounds.py:331`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::compound_index::compound_index_id;
use crate::compounds::floor::compound_floor_id;
use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{COMPOUND, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::risers::{riser_id, risers_id};

/// A compound node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CompoundSpec {
    /// The compound (1 to 8).
    pub n: u32,
    /// The source items it reads (its archive objects, Kit fields).
    pub sources: Vec<SourceId>,
}

/// `production.compound.<n>`.
pub fn compound_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(COMPOUND, &ids::number_key(n))
}

/// A compound's rows.
pub fn build_compound(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(COMPOUND)
}

/// `production.compound.<n>`: the compound index, its floor, its riser, every riser (the Compounds rows), then the
/// sources.
pub fn compound_node(ctx: &NodeCtx, spec: &CompoundSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&compound_index_id()?)?
        .node(&compound_floor_id(spec.n)?)?
        .node(&riser_id(spec.n)?)?
        .node(&risers_id()?)?
        .sources(&spec.sources);
    element_node(ctx, COMPOUND, &ids::number_key(spec.n), inputs, build_compound)
}
