//! `stadium.floor_ring.k<k:03>` (layer 4, package ST5): a facet's channel, edge and concourse slab
//! (`seoul_stadium_floor`). ST5's kernel here: `ring_facet(k, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{FLOOR_RING, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.floor_ring.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FLOOR_RING, &ids::facet_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FLOOR_RING)
}

/// `stadium.floor_ring.k<k:03>`: the openings, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&openings::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FLOOR_RING, &ids::facet_key(k), inputs, build)
}
