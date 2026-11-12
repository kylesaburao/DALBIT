//! `stadium.fork_face_cuts.all` (layer 3, package ST12): per tower, the rect each tie end plate covers on its face,
//! the stone the Towers cut (`seoul_stadium_wall_forks.face_cuts`). ST12's kernel here: `face_cuts(..) ->
//! Vec<FaceCut>`.

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::stadium::TowerFaceCuts;

use crate::error::StadiumError;
use crate::forks::tie;
use crate::names::ids;
use crate::names::kinds::{FORK_FACE_CUTS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.fork_face_cuts.all`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::all(FORK_FACE_CUTS)
}

/// The build: per tower in the shell's seat order, its cuts.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<TowerFaceCuts>> {
    unported(FORK_FACE_CUTS)
}

/// `stadium.fork_face_cuts.all`: every forked mouth's tie.
pub fn node(ctx: &NodeCtx, mouths: &[String]) -> Result<Node, StadiumError> {
    let ties = mouths.iter().map(|m| tie::id(m)).collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Tables).nodes(&ties)?;
    element_node(ctx, FORK_FACE_CUTS, ids::ALL, inputs, build)
}
