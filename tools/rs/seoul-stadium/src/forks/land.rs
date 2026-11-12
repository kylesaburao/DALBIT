//! `stadium.fork_tie_land.<AB>` (layer 3, package ST12): where a mouth's tie runs land on its two towers' faces
//! (`seoul_stadium_wall_forks_land`). ST12's kernels here: `land(&TowerFace, ..) -> Landing`, `face_shoe`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;

use crate::error::StadiumError;
use crate::forks::lattice;
use crate::names::ids;
use crate::names::kinds::{FORK_TIE_LAND, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A mouth's landing (ST12 names its fields).
pub type Landing = ();

/// `stadium.fork_tie_land.<AB>`.
pub fn id(mouth: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_TIE_LAND, mouth)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Landing> {
    unported(FORK_TIE_LAND)
}

/// `stadium.fork_tie_land.<AB>`: its lattice, each of its two towers' stone spec and form (the tower face), then
/// `consts`.
pub fn node(ctx: &NodeCtx, mouth: &str, towers: [TowerKey; 2], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let mut inputs = Inputs::new(Layer::Tables).node(&lattice::id(mouth)?)?;
    for t in towers {
        inputs = inputs.node(&ids::stone_spec(t)?)?.node(&ids::form(t)?)?;
    }
    element_node(ctx, FORK_TIE_LAND, mouth, inputs.sources(consts), build)
}
