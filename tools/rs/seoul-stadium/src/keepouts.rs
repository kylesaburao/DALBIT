//! `stadium.drum_wall.main` (layer 2, package ST2): the `stadium-drum-wall` keep-out, convex prisms on the drum line
//! from the street to the roof's top skin (design section 4, Q2 and Q9); no rows. ST2's kernel here:
//! `drum_wall(..) -> ElementOut<()>`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{DRUM_WALL, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.drum_wall.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(DRUM_WALL)
}

/// The build: the keep-outs alone.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(DRUM_WALL)
}

/// `stadium.drum_wall.main`: the Roof's shell, then `consts`.
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary).node(&ids::roof_shell()?)?.sources(consts);
    element_node(ctx, DRUM_WALL, MAIN, inputs, build)
}
