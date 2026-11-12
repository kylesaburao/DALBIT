//! `production.strips.<run n>` (layer 4, package PR5): one LED strip run's `Rig/led/<BindingKey>` model, its strips
//! broken round every `pa-carrier` keep-out by `STRIP_BREAK_CLEAR` (`strip_runs`, `rows`,
//! `seoul_production_strips.py`), each strip's ShowDomain the run's id and ShowSample its place. Its fact is the run's
//! `Show.Runs` row.

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::production::ShowRun;

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{Layer, STRIPS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::rings::ring_id;
use crate::show::fixturelist::fixture_rows_id;

/// A strip run's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct StripsSpec {
    /// The run's number (its id `RIG_RUN_ID`'s).
    pub run: u32,
    /// Its ring's id.
    pub ring: String,
    /// The keep-out tiles holding the `pa-carrier` keep-outs along it.
    pub tiles: Vec<NodeId>,
}

/// `production.strips.<run n>`.
pub fn strips_id(run: u32) -> Result<NodeId, ProductionError> {
    ids::production(STRIPS, &ids::number_key(run))
}

/// A run's strips and its `Show.Runs` row.
pub fn build_strips(_inputs: &BuildInputs) -> BuildResult<ShowRun> {
    unported(STRIPS)
}

/// `production.strips.<run n>`: the fixture rows (the run and its BindingKey), its ring, then the tiles.
pub fn strips_node(ctx: &NodeCtx, spec: &StripsSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&fixture_rows_id()?)?
        .node(&ring_id(&spec.ring)?)?
        .nodes(&spec.tiles)?;
    element_node(ctx, STRIPS, &ids::number_key(spec.run), inputs, build_strips)
}
