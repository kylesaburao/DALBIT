//! `stadium.wall_fork_saddle.<n:03>` (layer 2, package ST7): a fork saddle on a pier under a fork
//! (`seoul_stadium_wall_piers`), reserving `wall-structure`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::bearings;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_FORK_SADDLE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// `stadium.wall_fork_saddle.<n:03>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_FORK_SADDLE, &ids::serial_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(WALL_FORK_SADDLE)
}

/// `stadium.wall_fork_saddle.<n:03>`: the pier table, the fork bearings, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&grid::id()?)?
        .node(&bearings::id()?)?
        .sources(consts);
    element_node(ctx, WALL_FORK_SADDLE, &ids::serial_key(n), inputs, build)
}
