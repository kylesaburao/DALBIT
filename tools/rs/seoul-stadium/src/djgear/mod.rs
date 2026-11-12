//! `stadium.dj_set.<n>` (layer 4, package ST6; `seoul_stadium_djgear`): a DJ set's reveal and set models, its counter
//! ([`counter`]), gear ([`gear`]) and their layout ([`layout`]). ST6's kernel here: `dj_set(n, ..)`.

pub mod counter;
pub mod gear;
pub mod layout;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::djsets;
use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{DJ_SET, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::stage;

/// `stadium.dj_set.<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(DJ_SET, &ids::number_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(DJ_SET)
}

/// `stadium.dj_set.<n>`: the DJ sets, the stage, then `consts` (Kit's gear, the archive's counter).
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&djsets::id()?)?
        .node(&stage::id()?)?
        .sources(consts);
    element_node(ctx, DJ_SET, &ids::number_key(n), inputs, build)
}
