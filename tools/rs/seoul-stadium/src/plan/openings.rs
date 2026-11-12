//! `stadium.openings.main` (layer 1, package ST2): the openings in the floors (`seoul_stadium.peer_openings`):
//! Production's risers, Below's heads and the Towers' lobby cuts, reserving `opening`. ST2's kernel here:
//! `openings(..) -> ElementOut<Openings>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Openings;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{JOINTS, Layer, OPENINGS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.openings.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(OPENINGS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Openings> {
    unported(OPENINGS)
}

/// `stadium.openings.main`: Production's risers, the joints, the page peers `pages` (Below's and the Towers'), then
/// `consts`.
pub fn node(ctx: &NodeCtx, pages: &[SourceId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&ids::risers()?)?
        .node(&ids::all(JOINTS)?)?
        .sources(pages)
        .sources(consts);
    element_node(ctx, OPENINGS, MAIN, inputs, build)
}
