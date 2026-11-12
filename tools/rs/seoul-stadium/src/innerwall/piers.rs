//! `stadium.innerwall_piers.main` and `stadium.inner_pier.<n:03>` (layer 4, package ST9;
//! `seoul_stadium_innerwall_piers`): the standing set of inner piers, clear of the well lanes, joint lanes, cuts and
//! the arrival's lobby, and each pier's rows with its INNER_PIER strips. ST9's kernel here: `standing(..) ->
//! Vec<InnerPier>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::entrances::specs;
use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{INNER_PIER, INNERWALL_PIERS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// A standing inner pier (ST9 names its fields).
pub type InnerPier = ();

/// `stadium.innerwall_piers.main`.
pub fn set_id() -> Result<NodeId, StadiumError> {
    ids::main(INNERWALL_PIERS)
}

/// `stadium.inner_pier.<n:03>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(INNER_PIER, &ids::serial_key(n))
}

/// The standing set's build.
pub fn build_set(_inputs: &BuildInputs) -> BuildResult<Vec<InnerPier>> {
    unported(INNERWALL_PIERS)
}

/// A pier's build: its INNER_PIER strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(INNER_PIER)
}

/// `stadium.innerwall_piers.main`: the entrances' plan, the openings, the keep-out tiles it clears, then `consts`.
pub fn set_node(ctx: &NodeCtx, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&specs::id()?)?
        .node(&openings::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, INNERWALL_PIERS, MAIN, inputs, build_set)
}

/// `stadium.inner_pier.<n:03>`: the standing set, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill).node(&set_id()?)?.sources(consts);
    element_node(ctx, INNER_PIER, &ids::serial_key(n), inputs, build)
}
