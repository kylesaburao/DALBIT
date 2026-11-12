//! `production.monitors.main` (layer 3, package PR4, `seoul_production_monitors.py`): the perimeter monitors, any whose
//! clear square lies within the stair wells' keep (`head_reach + LANE_W`) moved along its ring (`place`,
//! `seoul_production_monitors.py:128`).

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::MonitorRow;

use crate::error::ProductionError;
use crate::names::ids::{self, MAIN, stadium};
use crate::names::kinds::{Layer, MONITORS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `production.monitors.main`.
pub fn monitors_id() -> Result<NodeId, ProductionError> {
    ids::production(MONITORS, MAIN)
}

/// The monitors' build.
pub fn build_monitors(_inputs: &BuildInputs) -> BuildResult<Vec<MonitorRow>> {
    unported(MONITORS)
}

/// `production.monitors.main`: the Stadium's openings (the wells, head reach and lane), then the archive monitors and
/// stage.
pub fn monitors_node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&ids::stadium_main(stadium::OPENINGS)?)?
        .sources(sources);
    element_node(ctx, MONITORS, MAIN, inputs, build_monitors)
}
