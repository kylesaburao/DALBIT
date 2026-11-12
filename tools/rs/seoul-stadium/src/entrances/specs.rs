//! `stadium.entrance_specs.main` (layer 1, package ST4): the 16 openings' specs, their parked stacks and the
//! `entrances` table (`seoul_stadium_entrances.specs`, `stacks`, `_record`). ST4's kernel here: `specs(..) ->
//! Vec<Spec>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::EntranceSpecs;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{ENTRANCE_SPECS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, openings, spans};

/// `stadium.entrance_specs.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(ENTRANCE_SPECS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<EntranceSpecs> {
    unported(ENTRANCE_SPECS)
}

/// `stadium.entrance_specs.main`: the spans, the openings, the pier table (the shoes' inner face), then `consts`.
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&spans::id()?)?
        .node(&openings::id()?)?
        .node(&grid::id()?)?
        .sources(consts);
    element_node(ctx, ENTRANCE_SPECS, MAIN, inputs, build)
}
