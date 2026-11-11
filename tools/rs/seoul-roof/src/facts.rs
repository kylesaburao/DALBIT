//! `roof.facts.main` (layer 2, package P11): the facts the Roof exports to Towers, Production and the client page.

use graph::{BuildInputs, Node};
use seoul_core::facts::{DryZone, RoofEdge, RoofReturn, RoofSpring};
use serde::{Deserialize, Serialize};

use crate::edges::end_frames_id;
use crate::error::RoofError;
use crate::names::ids::MAIN;
use crate::names::kinds::{FACTS, Layer, SEAT, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use seoul_core::facts::tower_key::TowerKey;

/// The exported facts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofFacts {
    /// The nine springs: per tower in seat order its spine, left edge and right edge (face points).
    pub springs: Vec<RoofSpring>,
    /// Each tower's edge chain, in seat order.
    pub edges: Vec<RoofEdge>,
    /// The arrival mouth's return.
    pub ret: RoofReturn,
    /// The dry zone.
    pub dry_zone: DryZone,
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<RoofFacts> {
    unported(FACTS)
}

/// `roof.facts.main`: the shell, the seats in seat order, the end frames, then the spine curves in seat order.
pub fn node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let seats = towers
        .iter()
        .map(|&t| tower_kind_id(SEAT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let curves = towers
        .iter()
        .map(|&t| tower_kind_id(SPINE_CURVE, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .nodes(&seats)?
        .node(&end_frames_id()?)?
        .nodes(&curves)?;
    element_node(ctx, FACTS, MAIN, inputs, build)
}
