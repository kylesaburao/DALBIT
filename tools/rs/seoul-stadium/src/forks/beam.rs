//! `stadium.fork_beam.<AB>` (layer 2, package ST10): a mouth's edge beam as the forks read it, from the Roof's
//! `MouthPlan` (its ends' faces and axis). ST10's kernel here: `beam_of(&MouthPlan, key) -> Beam`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{FORK_BEAM, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// A mouth's beam as the forks read it (ST10 names its fields).
pub type Beam = ();

/// `stadium.fork_beam.<AB>`.
pub fn id(mouth: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_BEAM, mouth)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Beam> {
    unported(FORK_BEAM)
}

/// `stadium.fork_beam.<AB>`: the Roof's mouth, the pier table, then `consts`.
pub fn node(ctx: &NodeCtx, mouth: &str, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::roof_mouth(mouth)?)?
        .node(&grid::id()?)?
        .sources(consts);
    element_node(ctx, FORK_BEAM, mouth, inputs, build)
}
