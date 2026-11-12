//! `stadium.wall_base.k<k:03>` and `stadium.wall_base_core.<j>` (layer 4, package ST3): the drum's fluted Charcoal
//! base per facet with its BASE_GROOVE strips, and its cores (`seoul_stadium_wall_base`). ST3's kernel here:
//! `base_facet(k, ..) -> ElementOut<Strips>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_BASE, WALL_BASE_CORE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::drum_plan;

/// `stadium.wall_base.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_BASE, &ids::facet_key(k))
}

/// `stadium.wall_base_core.<j>`.
pub fn core_id(j: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_BASE_CORE, &ids::number_key(j))
}

/// A facet's build: its BASE_GROOVE strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_BASE)
}

/// A core's build.
pub fn build_core(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(WALL_BASE_CORE)
}

/// `stadium.wall_base.k<k:03>`: the drum plan, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&drum_plan::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, WALL_BASE, &ids::facet_key(k), inputs, build)
}

/// `stadium.wall_base_core.<j>`: the drum plan, the keep-out tiles it clears, then `consts`.
pub fn core_node(ctx: &NodeCtx, j: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&drum_plan::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, WALL_BASE_CORE, &ids::number_key(j), inputs, build_core)
}
