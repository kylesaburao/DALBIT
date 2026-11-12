//! `production.compound_floor.<n>` (layer 1, package PR1): a compound's floor items reserved as `compound-floor`
//! (cabinets with `CAB_BASE`'s reveal, column base plates, the tray foot, fence feet), before its riser is placed.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::compound_index::compound_index_id;
use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{COMPOUND_FLOOR, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A compound floor node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CompoundFloorSpec {
    /// The compound (1 to 8).
    pub n: u32,
    /// The archive objects it reads (its cabinets, pylon columns, tray and fence panels).
    pub sources: Vec<SourceId>,
}

/// `production.compound_floor.<n>`.
pub fn compound_floor_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(COMPOUND_FLOOR, &ids::number_key(n))
}

/// A compound's floor keep-outs.
pub fn build_compound_floor(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(COMPOUND_FLOOR)
}

/// `production.compound_floor.<n>`: the compound index (its members' compound and shift), then its archive objects.
pub fn compound_floor_node(ctx: &NodeCtx, spec: &CompoundFloorSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&compound_index_id()?)?
        .sources(&spec.sources);
    element_node(
        ctx,
        COMPOUND_FLOOR,
        &ids::number_key(spec.n),
        inputs,
        build_compound_floor,
    )
}
