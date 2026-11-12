//! `production.fixture_rows.main` (layer 3, package PR4, `seoul_production_fixturelist.py`): every `Fixtures` row in
//! table order with its BindingKey (`fixture_rows`, `seoul_production_fixturelist.py:202`), the LED strip runs
//! (`led_runs`, `:224`) and their `ArchDomains` rows (`arch_domains`, `:257`).

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::FixtureRows;

use crate::compound_index::compound_index_id;
use crate::error::ProductionError;
use crate::names::ids::{self, MAIN, stadium};
use crate::names::kinds::{FIXTURE_ROWS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::pa::pa_ids;
use crate::rig::rings::ring_ids;
use crate::risers::risers_id;
use crate::show::laserrows::laser_sets_id;
use crate::show::spots::{detail_id, spots_id};

/// The fixture rows' reads.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct FixtureRowsSpec {
    /// The rings' ids, in order.
    pub rings: Vec<String>,
    /// The PA hangs, in order.
    pub hangs: Vec<u32>,
    /// The source items it reads (the archive's fixtures, Kit fields).
    pub sources: Vec<SourceId>,
}

/// `production.fixture_rows.main`.
pub fn fixture_rows_id() -> Result<NodeId, ProductionError> {
    ids::production(FIXTURE_ROWS, MAIN)
}

/// The rows' build.
pub fn build_fixture_rows(_inputs: &BuildInputs) -> BuildResult<FixtureRows> {
    unported(FIXTURE_ROWS)
}

/// `production.fixture_rows.main`: the compound index and risers (the Compounds rows), every ring and PA hang, the
/// spots, Detail and laser sets, the Stadium's interfaces (the washes and reveals), then the sources.
pub fn fixture_rows_node(ctx: &NodeCtx, spec: &FixtureRowsSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&compound_index_id()?)?
        .node(&risers_id()?)?
        .nodes(&ring_ids(&spec.rings)?)?
        .nodes(&pa_ids(&spec.hangs)?)?
        .node(&spots_id()?)?
        .node(&detail_id()?)?
        .node(&laser_sets_id()?)?
        .node(&ids::stadium_main(stadium::INTERFACES)?)?
        .sources(&spec.sources);
    element_node(ctx, FIXTURE_ROWS, MAIN, inputs, build_fixture_rows)
}
