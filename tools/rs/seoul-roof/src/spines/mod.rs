//! The spines (layer 2, package P9; `seoul_roof.spine_curves_of`, `seoul_roof_spines.py`): each spine's curve
//! ([`curve`], rules A2 and A3), its rows and `structure` keep-outs ([`spine`] over [`layout`], [`pieces`], [`solids`],
//! [`web`] and [`write`], rule A9), and the crown with the one `hub` keep-out ([`crown`]). [`consts`] holds the ported
//! constants and the Kit.Detail values read; [`sweep`] is rule A3's exact exit.

pub mod consts;
pub mod crown;
pub mod curve;
pub mod error;
pub mod layout;
pub mod pieces;
pub mod solids;
pub mod spine;
pub mod sweep;
pub mod web;
pub mod write;

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::SpineCurve;
use seoul_core::facts::shell::{Seat, ShellData};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::keepout::{FIXTURE, class};
use crate::names::kinds::{KEEPOFF, Layer, SEAT, SPINE, SPINE_CROWN, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{KeepOffFacts, shell_id, tower_kind_id};
use crate::spines::consts::SpineRules;
use crate::spines::crown::CrownFacts;
use crate::spines::spine::SpineFacts;
use seoul_core::facts::tower_key::TowerKey;

/// `roof.spine_crown.main`.
pub fn crown_id() -> Result<NodeId, RoofError> {
    ids::roof(SPINE_CROWN, MAIN)
}

/// A node input's output, decoded as the producer's `ElementOut<F>`.
fn read<F: serde::de::DeserializeOwned>(inputs: &BuildInputs, id: &NodeId) -> Result<ElementOut<F>, graph::BuildError> {
    inputs.get(&ids::link(Layer::Primary, id)?)
}

/// A spine's curve: the shell, the tower's seat and its keep-offs' `fixture` keep-outs ([`curve::spine_curve`]).
pub fn build_spine_curve(inputs: &BuildInputs, tower: TowerKey) -> BuildResult<SpineCurve> {
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let seat: ElementOut<Seat> = read(inputs, &tower_kind_id(SEAT, tower)?)?;
    let keepoff: ElementOut<KeepOffFacts> = read(inputs, &tower_kind_id(KEEPOFF, tower)?)?;
    let fixture = class(FIXTURE)?;
    let facts = curve::spine_curve(&shell.facts, &seat.facts, keepoff.keep_outs.as_slice(), &fixture)
        .map_err(RoofError::from)?;
    Ok(ElementOut {
        rows: seoul_core::ElementRows::new(
            seoul_core::ElementId::new(tower_kind_id(SPINE_CURVE, tower)?.as_str()).map_err(RoofError::from)?,
        ),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    })
}

/// A spine's rows, its `structure` keep-outs and its facts ([`spine::spine`]).
pub fn build_spine(inputs: &BuildInputs, tower: TowerKey) -> BuildResult<SpineFacts> {
    let curve: ElementOut<SpineCurve> = read(inputs, &tower_kind_id(SPINE_CURVE, tower)?)?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let rules = SpineRules::from_inputs(inputs)?;
    let id = tower_kind_id(SPINE, tower)?;
    Ok(spine::spine(&id, &curve.facts, shell.facts.root, &rules).map_err(RoofError::from)?)
}

/// The crown's rows and the `hub` ([`crown::crown`]) over every spine curve in seat order.
pub fn build_spine_crown(inputs: &BuildInputs, towers: &[TowerKey]) -> BuildResult<CrownFacts> {
    let curves = towers
        .iter()
        .map(|&t| Ok(read::<SpineCurve>(inputs, &tower_kind_id(SPINE_CURVE, t)?)?.facts))
        .collect::<Result<Vec<_>, graph::BuildError>>()?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let rules = SpineRules::from_inputs(inputs)?;
    Ok(crown::crown(&crown_id()?, &curves, &shell.facts, &rules).map_err(RoofError::from)?)
}

/// `roof.spine_curve.<T>`: the shell, the tower's seat and its keep-offs (`fixture`).
pub fn spine_curve_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&shell_id()?)?
        .node(&tower_kind_id(SEAT, t)?)?
        .node(&tower_kind_id(KEEPOFF, t)?)?;
    element_node(ctx, SPINE_CURVE, ids::tower_key(t), inputs, move |i| {
        build_spine_curve(i, t)
    })
}

/// `roof.spine.<T>`: the tower's spine curve, the shell, then `consts` (the Kit fields it reads, [`SpineRules`]).
pub fn spine_node(ctx: &NodeCtx, t: TowerKey, consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(SPINE_CURVE, t)?)?
        .node(&shell_id()?)?
        .sources(consts);
    element_node(ctx, SPINE, ids::tower_key(t), inputs, move |i| build_spine(i, t))
}

/// `roof.spine_crown.main`: every spine curve in seat order, the shell, then `consts` (the Kit fields it reads).
pub fn spine_crown_node(ctx: &NodeCtx, towers: &[TowerKey], consts: &[SourceId]) -> Result<Node, RoofError> {
    let curves = towers
        .iter()
        .map(|&t| tower_kind_id(SPINE_CURVE, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .nodes(&curves)?
        .node(&shell_id()?)?
        .sources(consts);
    let towers = towers.to_vec();
    element_node(ctx, SPINE_CROWN, MAIN, inputs, move |i| build_spine_crown(i, &towers))
}
