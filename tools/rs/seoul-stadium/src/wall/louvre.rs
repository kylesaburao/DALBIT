//! `stadium.wall_louvre.k<k:03>` (layer 4, package ST8): a facet's louvre blades and LOUVRE_EDGE strips
//! (`seoul_stadium_wall_louvres`), reserving `louvre`. ST8's kernel here: `louvres(k, ..) -> ElementOut<Strips>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_LOUVRE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{drum_plan, grid, screens};

/// `stadium.wall_louvre.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_LOUVRE, &ids::facet_key(k))
}

/// The build: its LOUVRE_EDGE strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_LOUVRE)
}

/// `stadium.wall_louvre.k<k:03>`: the pier table, the screens, the drum plan (`arch_top`), the keep-out tiles it
/// clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&grid::id()?)?
        .node(&screens::id()?)?
        .node(&drum_plan::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, WALL_LOUVRE, &ids::facet_key(k), inputs, build)
}
