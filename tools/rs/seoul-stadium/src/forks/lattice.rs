//! `stadium.fork_lattice.<AB>` (layer 3, package ST10): a mouth's forks, branches, pairs and crossings
//! (`seoul_stadium_wall_forks.layout`'s lattice): the numbering facts the members read. ST10's kernels here:
//! `branches(..)`, `pairs`, `crossing(..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::forks::beam;
use crate::names::ids;
use crate::names::kinds::{FORK_LATTICE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A mouth's lattice (ST10 names its fields).
pub type Lattice = ();

/// `stadium.fork_lattice.<AB>`.
pub fn id(mouth: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(FORK_LATTICE, mouth)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Lattice> {
    unported(FORK_LATTICE)
}

/// `stadium.fork_lattice.<AB>`: its beam, then `consts`.
pub fn node(ctx: &NodeCtx, mouth: &str, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Tables).node(&beam::id(mouth)?)?.sources(consts);
    element_node(ctx, FORK_LATTICE, mouth, inputs, build)
}
