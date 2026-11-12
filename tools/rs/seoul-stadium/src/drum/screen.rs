//! `stadium.end_screen.<n>` (layer 4, package ST3): an end screen over a joint (`seoul_stadium_drum`, `H_SCREEN`).
//! ST3's kernel here: `end_screen(..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{END_SCREEN, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{drum_plan, screens};

/// `stadium.end_screen.<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(END_SCREEN, &ids::number_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(END_SCREEN)
}

/// `stadium.end_screen.<n>`: the drum plan, the screens, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&drum_plan::id()?)?
        .node(&screens::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, END_SCREEN, &ids::number_key(n), inputs, build)
}
