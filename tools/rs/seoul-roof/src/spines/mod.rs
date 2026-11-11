//! The spines (layer 2, package P9): each spine's curve, its rows (`structure` keep-outs) and the crown with its hub
//! (`structure`, `hub`).

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::SpineCurve;

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{FIN, KEEPOFF, Layer, SEAT, SPINE, SPINE_CROWN, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use seoul_core::facts::tower_key::TowerKey;

/// `roof.spine_crown.main`.
pub fn crown_id() -> Result<NodeId, RoofError> {
    ids::roof(SPINE_CROWN, MAIN)
}

/// A spine's curve.
pub fn build_spine_curve(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<SpineCurve> {
    unported(SPINE_CURVE)
}

/// A spine's rows and `structure` keep-outs.
pub fn build_spine(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(SPINE)
}

/// The crown's rows, its `structure` keep-outs and the `hub`.
pub fn build_spine_crown(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(SPINE_CROWN)
}

/// `roof.spine_curve.<T>`: the shell, the tower's seat, fin keep-outs and keep-offs (`fixture`).
pub fn spine_curve_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&tower_kind_id(SEAT, t)?)?
        .node(&tower_kind_id(FIN, t)?)?
        .node(&tower_kind_id(KEEPOFF, t)?)?;
    element_node(ctx, SPINE_CURVE, ids::tower_key(t), inputs, move |i| {
        build_spine_curve(i, t)
    })
}

/// `roof.spine.<T>`: the tower's spine curve and the shell.
pub fn spine_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .node(&shell_id()?)?;
    element_node(ctx, SPINE, ids::tower_key(t), inputs, move |i| build_spine(i, t))
}

/// `roof.spine_crown.main`: every spine curve in seat order and the shell.
pub fn spine_crown_node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let curves = towers
        .iter()
        .map(|&t| tower_kind_id(SPINE_CURVE, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary).nodes(&curves)?.node(&shell_id()?)?;
    element_node(ctx, SPINE_CROWN, MAIN, inputs, build_spine_crown)
}
