//! `stadium.floor_audience.s<k>` (layer 4, package ST5): a sector's audience slab strip fill
//! (`seoul_stadium_floor`). ST5's kernel here: `audience(k, &Openings)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{FLOOR_AUDIENCE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.floor_audience.s<k>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FLOOR_AUDIENCE, &ids::sector_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FLOOR_AUDIENCE)
}

/// `stadium.floor_audience.s<k>`: the openings, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&openings::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FLOOR_AUDIENCE, &ids::sector_key(k), inputs, build)
}
