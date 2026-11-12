//! `stadium.wall_joint_beam.<n>` (layer 2, package ST7): a joint's beam over its opening to the ring top
//! (`seoul_stadium_wall_beams`), reserving `wall-structure`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{JOINTS, Layer, WALL_JOINT_BEAM};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// `stadium.wall_joint_beam.<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_JOINT_BEAM, &ids::number_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(WALL_JOINT_BEAM)
}

/// `stadium.wall_joint_beam.<n>`: the pier table, the joints, Production's rig envelopes, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&grid::id()?)?
        .node(&ids::all(JOINTS)?)?
        .node(&ids::rig_envelopes()?)?
        .sources(consts);
    element_node(ctx, WALL_JOINT_BEAM, &ids::number_key(n), inputs, build)
}
