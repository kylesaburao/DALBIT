//! `stadium.column.<id>` (layer 4, package ST3): a perimeter column the plan keeps (`seoul_stadium_drum`,
//! `C_COLUMN`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{COLUMN, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::drum_plan;

/// `stadium.column.<id>`.
pub fn id(key: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(COLUMN, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(COLUMN)
}

/// `stadium.column.<id>`: the drum plan, the keep-out tiles it clears, then `consts` (its archive object).
pub fn node(ctx: &NodeCtx, key: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&drum_plan::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, COLUMN, key, inputs, build)
}
