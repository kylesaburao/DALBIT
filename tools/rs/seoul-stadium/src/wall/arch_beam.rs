//! `stadium.wall_arch.k<k:03>` (layer 2, package ST7): a facet's piece of the arch beam with its ARCH_LINE strips
//! (`seoul_stadium_wall_beams`), reserving `wall-structure`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_ARCH};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, spans};

/// `stadium.wall_arch.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_ARCH, &ids::facet_key(k))
}

/// The build: its ARCH_LINE strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_ARCH)
}

/// `stadium.wall_arch.k<k:03>`: the spans (the arch), the pier table, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&spans::id()?)?
        .node(&grid::id()?)?
        .sources(consts);
    element_node(ctx, WALL_ARCH, &ids::facet_key(k), inputs, build)
}
