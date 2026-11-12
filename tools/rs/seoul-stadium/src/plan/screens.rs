//! `stadium.screens.main` (layer 1, package ST2): the end screens over the joints (`seoul_stadium_joints.screens`),
//! reserving `joint-lane`. ST2's kernel here: `screens(..) -> Vec<Screen>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Screen;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{JOINTS, Layer, SCREENS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.screens.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(SCREENS)
}

/// The build: one screen per joint, numbered from 1.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<Screen>> {
    unported(SCREENS)
}

/// `stadium.screens.main`: the joints, then `consts`.
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface).node(&ids::all(JOINTS)?)?.sources(consts);
    element_node(ctx, SCREENS, MAIN, inputs, build)
}
