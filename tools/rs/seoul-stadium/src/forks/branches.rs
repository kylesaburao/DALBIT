//! `stadium.fork_branches.<AB>` (layer 3, package ST13): a mouth's branches from feet to shoes, giving way where they
//! would cross a member or the Towers' `bearer` (`seoul_stadium_wall_forks`), reserving `fork`. ST13's kernel here:
//! `branches(..) -> ElementOut<_>`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::lattice;
use crate::names::ids;
use crate::names::kinds::{FORK_BRANCHES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.fork_branches.<AB>`.
pub fn id(mouth: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_BRANCHES, mouth)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FORK_BRANCHES)
}

/// `stadium.fork_branches.<AB>`: its lattice, its feet and shoes (by node id), the keep-out tiles it clears, then
/// `consts`.
pub fn node(
    ctx: &NodeCtx,
    mouth: &str,
    ends: &[NodeId],
    tiles: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&lattice::id(mouth)?)?
        .nodes(ends)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FORK_BRANCHES, mouth, inputs, build)
}
