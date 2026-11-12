//! `stadium.fork_glass.<AB>.<cell>` (layer 4, package ST14, waiting on S4's transparency): a lattice cell's black
//! glass pane and beads, clear of every fork and Roof mouth keep-out and the Towers' `bearer`, reserving `fork`.
//! ST14's kernels here: `cells(&Lattice, &Tie) -> Vec<Cell>`, `pane(&Cell, &KeepOutView) -> PaneRows`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::{lattice, tie};
use crate::names::ids;
use crate::names::kinds::{FORK_GLASS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.fork_glass.<AB>.<cell>`.
pub fn id(mouth: &str, cell: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_GLASS, &ids::fork_glass_key(mouth, cell))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FORK_GLASS)
}

/// `stadium.fork_glass.<AB>.<cell>`: its mouth's lattice and tie, the keep-out tiles it clears, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    mouth: &str,
    cell: u32,
    tiles: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&lattice::id(mouth)?)?
        .node(&tie::id(mouth)?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FORK_GLASS, &ids::fork_glass_key(mouth, cell), inputs, build)
}
