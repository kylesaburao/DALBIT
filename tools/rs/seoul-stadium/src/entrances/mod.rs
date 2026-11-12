//! The entrances (package ST4; `seoul_stadium_entrances`): `stadium.entrance_specs.main` (layer 1, [`specs`]) and
//! `stadium.entrance.<Key>` (layer 4, here): each of the 16 openings' frame, doors, jambs, canopy, panel (reserving
//! `lobby-panel`) and totems, with the `DoorLeaf` child models in the seven doored entrances ([`leaves`]). ST4's
//! kernel here: `entrance(&Spec, ..) -> ElementOut<EntranceFacts>`.

pub mod canopy;
pub mod doors;
pub mod frame;
pub mod leaves;
pub mod lobby_panel;
pub mod records;
pub mod specs;
pub mod totems;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{ENTRANCE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// An entrance's facts for its checks and the page (ST4 names its fields).
pub type EntranceFacts = ();

/// `stadium.entrance.<Key>`.
pub fn id(key: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(ENTRANCE, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<EntranceFacts> {
    unported(ENTRANCE)
}

/// `stadium.entrance.<Key>`: the entrances' plan, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, key: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&specs::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, ENTRANCE, key, inputs, build)
}
