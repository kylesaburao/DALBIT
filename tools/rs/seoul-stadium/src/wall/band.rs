//! `stadium.wall_band.k<k:03>` (layer 4, package ST8): a facet's BAND strips (`seoul_stadium_wall_band`; no own
//! parts). ST8's kernel here: `band_facet(k, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_BAND};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// `stadium.wall_band.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_BAND, &ids::facet_key(k))
}

/// The build: its BAND strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_BAND)
}

/// `stadium.wall_band.k<k:03>`: the pier table, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&grid::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, WALL_BAND, &ids::facet_key(k), inputs, build)
}
