//! `roof.deck_run.l<k>.p<pass>.b<bay:03>`: one cover bay's boards (rows `house.roof.deck.<k>.<pass>.<bay:03d>.<board>`),
//! lifted over `structure`, `lattice` and `node` and kept under `skin-inner`.

use graph::{BuildInputs, Node, NodeId};

use crate::deck::cover::cover_id;
use crate::error::RoofError;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{DECK_RUN, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::shell_id;

/// A deck run's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RunSpec {
    /// The lobe.
    pub lobe: u32,
    /// The pass (fan or strip).
    pub pass: u32,
    /// The cover's bay.
    pub bay: u32,
    /// The keep-out tiles its region touches (`structure`, `lattice`, `node`, `skin-inner`).
    pub tiles: Vec<NodeId>,
}

/// A run's rows (facts: P16's `RunFacts`, its misfits and `FinCut`).
pub fn build_run(_inputs: &BuildInputs, _spec: &RunSpec) -> BuildResult<()> {
    unported(DECK_RUN)
}

/// `roof.deck_run.<key>`: the lobe's cover, the shell, the lobe's lines, then the tiles.
pub fn run_node(ctx: &NodeCtx, spec: &RunSpec) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&cover_id(spec.lobe)?)?
        .node(&shell_id()?)?
        .node(&lines_id(spec.lobe)?)?
        .nodes(&spec.tiles)?;
    let key = ids::run_key(spec.lobe, spec.pass, spec.bay);
    let spec = spec.clone();
    element_node(ctx, DECK_RUN, &key, inputs, move |i| build_run(i, &spec))
}
