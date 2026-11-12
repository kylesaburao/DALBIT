//! `stadium.joint_band.<T>` (layer 2, package ST7): the RING_BAND strips round a tower's collar
//! (`seoul_stadium_joint_band`), reserving `ring-band`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::StadiumError;
use crate::joint::block;
use crate::names::ids;
use crate::names::kinds::JOINT_BAND;
use crate::node::{BuildResult, NodeCtx, element_node, unported};

/// `stadium.joint_band.<T>`.
pub fn id(t: TowerKey) -> Result<NodeId, StadiumError> {
    ids::stadium(JOINT_BAND, ids::tower_key(t))
}

/// The build: the band's strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(JOINT_BAND)
}

/// `stadium.joint_band.<T>`: the joint's shared inputs (`block::tower_inputs`), its block, then `consts`.
pub fn node(ctx: &NodeCtx, t: TowerKey, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = block::tower_inputs(t)?.node(&block::id(t)?)?.sources(consts);
    element_node(ctx, JOINT_BAND, ids::tower_key(t), inputs, build)
}
