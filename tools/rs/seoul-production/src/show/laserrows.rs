//! `production.laser_sets.main` (layer 3, package PR4, `seoul_production_laserrows.py`): brief 51's new laser sets as
//! placed (`layout`, `seoul_production_laserrows.py:226`): the Centre ring on the deck and the Edge ring on the masts,
//! their emitters, posts and deck values; and the added lasers' rows (`rows`).

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::LaserSets;

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN, stadium};
use crate::names::kinds::{LASER_SETS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::show::monitors::monitors_id;
use crate::show::spots::{detail_id, spots_id};

/// `production.laser_sets.main`.
pub fn laser_sets_id() -> Result<NodeId, ProductionError> {
    ids::production(LASER_SETS, MAIN)
}

/// The sets' build.
pub fn build_laser_sets(_inputs: &BuildInputs) -> BuildResult<LaserSets> {
    unported(LASER_SETS)
}

/// `production.laser_sets.main`: the spots, monitors and Detail, the Stadium's interfaces (the podium), then the
/// source items it reads (Kit's rig).
pub fn laser_sets_node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&spots_id()?)?
        .node(&monitors_id()?)?
        .node(&detail_id()?)?
        .node(&ids::stadium_main(stadium::INTERFACES)?)?
        .sources(sources);
    element_node(ctx, LASER_SETS, MAIN, inputs, build_laser_sets)
}
