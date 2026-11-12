//! `stadium.wall_pane.k<k:03>` (layer 4, package ST8, waiting on S4's transparency): a facet's panes, each clear of
//! every keep-out by its clearance. ST8's kernel here: `pane(k, &impl KeepOutSource, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_PANE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// `stadium.wall_pane.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_PANE, &ids::facet_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(WALL_PANE)
}

/// `stadium.wall_pane.k<k:03>`: the pier table, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&grid::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, WALL_PANE, &ids::facet_key(k), inputs, build)
}
