//! `stadium.fork_lines.<AB>.<Ccw|Cw>` (layer 3, package ST13): one side's fork line strips on a mouth's branches
//! (`FAMILY.LINE_STRIP`), reserving `fork-light`. ST13's kernel here: `strips(..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::forks::{branches, lattice};
use crate::names::ids;
use crate::names::kinds::{FORK_LINES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.fork_lines.<AB>.<side>` (`ids::CCW` or `ids::CW`).
pub fn id(mouth: &str, side: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_LINES, &ids::fork_lines_key(mouth, side))
}

/// The build: the side's strips.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(FORK_LINES)
}

/// `stadium.fork_lines.<AB>.<side>`: its mouth's lattice and branches, then `consts`.
pub fn node(ctx: &NodeCtx, mouth: &str, side: &str, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&lattice::id(mouth)?)?
        .node(&branches::id(mouth)?)?
        .sources(consts);
    element_node(ctx, FORK_LINES, &ids::fork_lines_key(mouth, side), inputs, build)
}
