//! `stadium.wall_ring.k<k:03>` (layer 2, package ST7): a facet's ring beam with its cap, light and RING_LINE strips
//! (`seoul_stadium_wall_beams`), reserving `wall-ring-cap`. ST7's kernel here: `ring_facet(k, &WallPlan,
//! &ForkBearings, ..) -> ElementOut<Strips>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::forks::bearings;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_RING};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, spans};

/// `stadium.wall_ring.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_RING, &ids::facet_key(k))
}

/// The build: its RING_LINE strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_RING)
}

/// `stadium.wall_ring.k<k:03>`: the pier table, the spans, the fork bearings, Production's rig envelopes, then
/// `consts`.
pub fn node(ctx: &NodeCtx, k: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&grid::id()?)?
        .node(&spans::id()?)?
        .node(&bearings::id()?)?
        .node(&ids::rig_envelopes()?)?
        .sources(consts);
    element_node(ctx, WALL_RING, &ids::facet_key(k), inputs, build)
}
