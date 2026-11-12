//! `stadium.interfaces.main` (layer 2, package ST6; `seoul_stadium.interfaces`): the values peers read, the page's
//! `interfaces` table. ST6's kernel here: `interfaces(..) -> Interfaces`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Interfaces;

use crate::djsets;
use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{INTERFACES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::stage;

/// `stadium.interfaces.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(INTERFACES)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Interfaces> {
    unported(INTERFACES)
}

/// `stadium.interfaces.main`: the DJ sets, the stage, then `consts`.
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&djsets::id()?)?
        .node(&stage::id()?)?
        .sources(consts);
    element_node(ctx, INTERFACES, MAIN, inputs, build)
}
