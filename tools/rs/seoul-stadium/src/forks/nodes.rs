//! `stadium.fork_node.<k:03>` (layer 3, package ST13): a crossing's node plates, packed plates, bolts and tenons
//! (`seoul_stadium_wall_forks`, `NODE_ID`). ST13's kernel here: `node(k, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::lattice;
use crate::names::ids;
use crate::names::kinds::{FORK_NODE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.fork_node.<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_NODE, &ids::serial_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(FORK_NODE)
}

/// `stadium.fork_node.<k:03>`: its mouth's lattice, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, mouth: &str, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables).node(&lattice::id(mouth)?)?.sources(consts);
    element_node(ctx, FORK_NODE, &ids::serial_key(k), inputs, build)
}
