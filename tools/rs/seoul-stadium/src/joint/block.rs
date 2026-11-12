//! `stadium.joint.<T>` (layer 2, package ST7): a tower's joint block and the collar's opening
//! (`seoul_stadium_joint_block`), rows `JointBlock<T>_<n>`, reserving `joint-block`; its fact is the opening's quad
//! the Towers' collar subtracts. ST7's kernel here: `joint(t, &TowerFace, &Joint) -> ElementOut<JointQuad>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::JointQuad;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{JOINT, JOINTS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, spans};

/// `stadium.joint.<T>`.
pub fn id(t: TowerKey) -> Result<NodeId, StadiumError> {
    ids::stadium(JOINT, ids::tower_key(t))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<JointQuad> {
    unported(JOINT)
}

/// The inputs a tower's joint nodes share: its stone spec and form (the tower face), the joints, the pier table (the
/// grid's fronts), the spans (the arch's face).
pub(crate) fn tower_inputs(t: TowerKey) -> Result<Inputs, StadiumError> {
    Inputs::new(Layer::Primary)
        .node(&ids::stone_spec(t)?)?
        .node(&ids::form(t)?)?
        .node(&ids::all(JOINTS)?)?
        .node(&grid::id()?)?
        .node(&spans::id()?)
}

/// `stadium.joint.<T>`: [`tower_inputs`], then `consts`.
pub fn node(ctx: &NodeCtx, t: TowerKey, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = tower_inputs(t)?.sources(consts);
    element_node(ctx, JOINT, ids::tower_key(t), inputs, build)
}
