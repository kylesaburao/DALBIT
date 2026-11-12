//! `production.hangers.main` (layer 2, package PR3): one ring hanger per ring and spine under the Roof's spine curves,
//! plumb over the band or raked from the hang tip, with a saddle under a sloped hang (`ring_hangers`,
//! `seoul_production_spines.py:248`), and their rows.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::peers::Hanger;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{HANGERS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::rings::ring_ids;

/// `production.hangers.main`.
pub fn hangers_id() -> Result<NodeId, ProductionError> {
    ids::production(HANGERS, MAIN)
}

/// The hangers' build.
pub fn build_hangers(_inputs: &BuildInputs) -> BuildResult<Vec<Hanger>> {
    unported(HANGERS)
}

/// `production.hangers.main`: each tower's spine curve, every ring, then the archive's primary hangers.
pub fn hangers_node(
    ctx: &NodeCtx,
    towers: &[TowerKey],
    rings: &[String],
    sources: &[SourceId],
) -> Result<Node, ProductionError> {
    let curves = towers
        .iter()
        .map(|&t| ids::spine_curve(t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .nodes(&curves)?
        .nodes(&ring_ids(rings)?)?
        .sources(sources);
    element_node(ctx, HANGERS, MAIN, inputs, build_hangers)
}
