//! `stadium.riser_trim.<n>` (layer 2, package ST5): a riser opening's thin trim (`seoul_stadium_floor`,
//! `ROLE_TRIM`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, RISER_TRIM};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.riser_trim.<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(RISER_TRIM, &ids::number_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(RISER_TRIM)
}

/// `stadium.riser_trim.<n>`: the openings, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary).node(&openings::id()?)?.sources(consts);
    element_node(ctx, RISER_TRIM, &ids::number_key(n), inputs, build)
}
