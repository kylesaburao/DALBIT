//! `stadium.fork_shoe.<k:03>` (layer 3, package ST11): a top shoe on a mouth's edge beam
//! (`seoul_stadium_wall_forks_ends`), keeping `LINE_REVEAL` off the mouth's trim, reserving `fork`. ST11's kernel
//! here: `shoe(&Beam, .., &MouthTrim) -> Shoe`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::beam;
use crate::names::ids;
use crate::names::kinds::{FORK_SHOE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A top shoe (ST11 names its fields).
pub type Shoe = ();

/// `stadium.fork_shoe.<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_SHOE, &ids::serial_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Shoe> {
    unported(FORK_SHOE)
}

/// `stadium.fork_shoe.<k:03>`: its mouth's beam, the Roof's mouth (its trim), the keep-out tiles it clears, then
/// `consts`.
pub fn node(ctx: &NodeCtx, k: u32, mouth: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&beam::id(mouth)?)?
        .node(&ids::roof_mouth(mouth)?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FORK_SHOE, &ids::serial_key(k), inputs, build)
}
