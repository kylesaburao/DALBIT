//! `stadium.wall_grid.main` (layer 1, package ST2): the pier table (`seoul_stadium_wall_grid.piers`), reserving the
//! `wall-pier` strips. ST2's kernel here: `pier_table(..) -> ElementOut<PierTable>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::PierTable;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{JOINTS, Layer, WALL_GRID};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::spans;

/// `stadium.wall_grid.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(WALL_GRID)
}

/// The build: the pier table in `pier_bearings` order.
pub fn build(_inputs: &BuildInputs) -> BuildResult<PierTable> {
    unported(WALL_GRID)
}

/// `stadium.wall_grid.main`: the spans, the joints, then `consts`.
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&spans::id()?)?
        .node(&ids::all(JOINTS)?)?
        .sources(consts);
    element_node(ctx, WALL_GRID, MAIN, inputs, build)
}
