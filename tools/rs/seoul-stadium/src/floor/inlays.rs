//! `stadium.floor_inlay.<bands|joints|lines|slot>` (layer 4, package ST5): the floor's flush inlays, cut at the
//! well heads, trims, runner and lobby keep-outs (`seoul_stadium_floor`; keys `crate::names::ids::INLAYS`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::floor::runner;
use crate::names::ids;
use crate::names::kinds::{FLOOR_INLAY, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.floor_inlay.<key>`.
pub fn id(key: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FLOOR_INLAY, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FLOOR_INLAY)
}

/// `stadium.floor_inlay.<key>`: the openings, the runner, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, key: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&openings::id()?)?
        .node(&runner::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FLOOR_INLAY, key, inputs, build)
}
