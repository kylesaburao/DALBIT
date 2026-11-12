//! `production.pa.<n>` (layer 1, package PR3): a central PA hang (`_pa_hangs`, `seoul_production.py:588`, numbered
//! in plan azimuth order), its steel and ram rows, and its carrier reserved as `pa-carrier`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::PaHang;

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{Layer, PA};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::rings::ring_ids;

/// `production.pa.<n>`.
pub fn pa_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(PA, &ids::number_key(n))
}

/// The ids of every PA hang node, in order.
pub fn pa_ids(hangs: &[u32]) -> Result<Vec<NodeId>, ProductionError> {
    hangs.iter().map(|&n| pa_id(n)).collect()
}

/// A hang's build.
pub fn build_pa(_inputs: &BuildInputs) -> BuildResult<PaHang> {
    unported(PA)
}

/// `production.pa.<n>`: every ring (the ram's ring bracket), then the source items it reads (the archive's PA
/// objects, Kit's `Ripple.Travel`).
pub fn pa_node(ctx: &NodeCtx, n: u32, rings: &[String], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).nodes(&ring_ids(rings)?)?.sources(sources);
    element_node(ctx, PA, &ids::number_key(n), inputs, build_pa)
}
