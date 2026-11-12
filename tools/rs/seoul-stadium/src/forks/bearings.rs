//! `stadium.fork_bearings.all` (layer 2, package ST10): the pier bearings a fork stands on, those under a mouth edge
//! beam (`seoul_stadium_wall_forks.fork_bearings`), from the mouths' end faces and axes alone (SC's kernel `covers`
//! and `under`, design section 5). ST10's kernel here: `fork_bearings(..) -> ForkBearings`.

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::stadium::ForkBearings;

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{FORK_BEARINGS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// `stadium.fork_bearings.all`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::all(FORK_BEARINGS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<ForkBearings> {
    unported(FORK_BEARINGS)
}

/// `stadium.fork_bearings.all`: the Roof's mouths (the forked ones, by key), then the pier table.
pub fn node(ctx: &NodeCtx, mouths: &[String]) -> Result<Node, StadiumError> {
    let mouth_ids = mouths
        .iter()
        .map(|m| ids::roof_mouth(m))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary).nodes(&mouth_ids)?.node(&grid::id()?)?;
    element_node(ctx, FORK_BEARINGS, ids::ALL, inputs, build)
}
