//! `stadium.lobby_ceiling.main` (layer 4, package ST4): the arrival lobby's ceiling backing and slats
//! (`seoul_stadium_lobby`), clear of `lobby-panel`. ST4's kernel here: `lobby_ceiling(..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::entrances::specs;
use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{LOBBY_CEILING, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.lobby_ceiling.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(LOBBY_CEILING)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(LOBBY_CEILING)
}

/// `stadium.lobby_ceiling.main`: the entrances' plan, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&specs::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, LOBBY_CEILING, MAIN, inputs, build)
}
