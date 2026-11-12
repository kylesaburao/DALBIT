//! `stadium.dj_sets.main` (layer 2, package ST6; `seoul_stadium_djsets`): the stand ring, the sets' stands and
//! bearings, and every stand's approach from the stage's step-off. ST6's kernel here: `dj_sets(..) -> DjSets`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::DjSets;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{DJ_SETS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::stage;

/// `stadium.dj_sets.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(DJ_SETS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<DjSets> {
    unported(DJ_SETS)
}

/// `stadium.dj_sets.main`: the stage (its step-off and open side), then `consts` (Kit, the archive's counter,
/// Plan's `CLEAR_AISLE`).
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary).node(&stage::id()?)?.sources(consts);
    element_node(ctx, DJ_SETS, MAIN, inputs, build)
}
