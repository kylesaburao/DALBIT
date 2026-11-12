//! `stadium.drum_plan.main` (layer 1, package ST2): what the drum's builders share (`seoul_stadium_drum.Plan`).
//! ST2's kernel here: `drum_plan(..) -> DrumPlan`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::DrumPlan;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{DRUM_PLAN, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, omitted, screens, spans};

/// `stadium.drum_plan.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(DRUM_PLAN)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<DrumPlan> {
    unported(DRUM_PLAN)
}

/// `stadium.drum_plan.main`: the spans, the screens, the pier table, the omitted objects, then `consts` (the
/// archive's fascias, the Roof's constants as Kit fields).
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&spans::id()?)?
        .node(&screens::id()?)?
        .node(&grid::id()?)?
        .node(&omitted::id()?)?
        .sources(consts);
    element_node(ctx, DRUM_PLAN, MAIN, inputs, build)
}
