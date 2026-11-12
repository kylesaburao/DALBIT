//! `stadium.fork_foot.<n:03>` (layer 3, package ST11): a fork's foot on the ring beam, its knuckle, sockets, base and
//! uplight housing (`seoul_stadium_wall_forks_knuckle`), clear of `wall-ring-cap` and `wall-pier`, reserving `fork`
//! and `fork-light`. ST11's kernels here: `foot(..) -> Foot`, `top(.., &KeepOutView) -> Knuckle`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::lattice;
use crate::names::ids;
use crate::names::kinds::{FORK_FOOT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A fork's foot (ST11 names its fields).
pub type Foot = ();

/// `stadium.fork_foot.<n:03>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_FOOT, &ids::serial_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Foot> {
    unported(FORK_FOOT)
}

/// `stadium.fork_foot.<n:03>`: its mouth's lattice, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, mouth: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&lattice::id(mouth)?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FORK_FOOT, &ids::serial_key(n), inputs, build)
}
