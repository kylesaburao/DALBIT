//! `stadium.well_head.<n>` (layer 2, package ST5): a well's head, its brass nosing, glass guard and stair sign
//! (`seoul_stadium_floor._well_head`), reserving `well-head` (grown by `head_reach`) and `well-lane` (`LANE_W`).
//! ST5's kernel here: `well_head(&HeadSpec) -> ElementOut<HeadFacts>`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WELL_HEAD};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// A head's facts (its frame and lanes; ST5 names its fields).
pub type HeadFacts = ();

/// `stadium.well_head.<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WELL_HEAD, &ids::number_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<HeadFacts> {
    unported(WELL_HEAD)
}

/// `stadium.well_head.<n>`: the openings, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary).node(&openings::id()?)?.sources(consts);
    element_node(ctx, WELL_HEAD, &ids::number_key(n), inputs, build)
}
