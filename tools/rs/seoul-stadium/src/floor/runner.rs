//! `stadium.floor_runner.main` (layer 4, package ST5): the runner and its edges (`seoul_stadium_floor`,
//! `ROLE_RUNNER`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{FLOOR_RUNNER, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.floor_runner.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(FLOOR_RUNNER)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FLOOR_RUNNER)
}

/// `stadium.floor_runner.main`: the openings, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&openings::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FLOOR_RUNNER, MAIN, inputs, build)
}
