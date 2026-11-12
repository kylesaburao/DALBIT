//! `stadium.fork_tie.<AB>` (layer 3, package ST12): the bronze tie through a mouth's crossings, straight runs as the
//! Python builds them (Q4), with its end shoes on the tower faces (`seoul_stadium_wall_forks_tie`), reserving
//! `fork`. ST12's kernels here: `split_packs`, `fit_end`, `tabs`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::{land, lattice};
use crate::names::ids;
use crate::names::kinds::{FORK_TIE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A mouth's tie (ST12 names its fields).
pub type Tie = ();

/// `stadium.fork_tie.<AB>`.
pub fn id(mouth: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_TIE, mouth)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Tie> {
    unported(FORK_TIE)
}

/// `stadium.fork_tie.<AB>`: its lattice, its landing, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, mouth: &str, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&lattice::id(mouth)?)?
        .node(&land::id(mouth)?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, FORK_TIE, mouth, inputs, build)
}
