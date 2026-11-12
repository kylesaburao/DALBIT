//! `stadium.fork_runs.main` (layer 5, package ST15): the fork line runs' models, domains and samples
//! (`seoul_stadium_wall_fork_runs`). ST15's kernel here: `fork_runs(..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{FORK_RUNS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::show::runs::RunFacts;

/// `stadium.fork_runs.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(FORK_RUNS)
}

/// The build: each run's facts.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<RunFacts>> {
    unported(FORK_RUNS)
}

/// `stadium.fork_runs.main`: the fork line nodes, then `consts`.
pub fn node(ctx: &NodeCtx, lines: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Show).nodes(lines)?.sources(consts);
    element_node(ctx, FORK_RUNS, MAIN, inputs, build)
}
