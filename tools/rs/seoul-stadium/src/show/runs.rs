//! `stadium.wall_line.<role>.<n>` (layer 5, package ST15): one wall line run's model with its ShowDomain and
//! ShowSample, from its strips' facts (`seoul_stadium_wall_line_runs`). ST15's kernel here: `run(role, n,
//! &[StripFact]) -> ElementOut<RunFacts>`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_LINE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A run's facts (its domain row and sample count; ST15 names its fields).
pub type RunFacts = ();

/// `stadium.wall_line.<role>.<n>`.
pub fn id(role: &str, n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_LINE, &ids::wall_line_key(role, n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<RunFacts> {
    unported(WALL_LINE)
}

/// `stadium.wall_line.<role>.<n>`: the nodes whose strip facts it gathers, then `consts`.
pub fn node(ctx: &NodeCtx, role: &str, n: u32, strips: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Show).nodes(strips)?.sources(consts);
    element_node(ctx, WALL_LINE, &ids::wall_line_key(role, n), inputs, build)
}
