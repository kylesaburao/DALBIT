//! The Roof's primaries (layer 2, package P8): the trusses and band, each tower as the Roof reads it, the keep-outs
//! at the towers (`fin`, `slot`, `beam-gap`, `fixture`), each seat and the shell's data. Inputs follow design section
//! 5's order; `consts` are the source items a kind reads (Kit fields, `context_plan` constants); the datum constants
//! are code.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::shell::{Seat, ShellData};
use seoul_core::facts::{RoofBand, RoofHeights, RoofTower, Truss};

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{BAND, FIN, KEEPOFF, Layer, SEAT, SHELL, SLOT, TOWER, TRUSSES};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use seoul_core::facts::tower_key::TowerKey;

/// `roof.trusses.main`.
pub fn trusses_id() -> Result<NodeId, RoofError> {
    ids::roof(TRUSSES, MAIN)
}

/// `roof.band.main`.
pub fn band_id() -> Result<NodeId, RoofError> {
    ids::roof(BAND, MAIN)
}

/// `roof.<kind>.<T>` for a per-tower kind.
pub fn tower_kind_id(kind: &str, t: TowerKey) -> Result<NodeId, RoofError> {
    ids::roof(kind, ids::tower_key(t))
}

/// `roof.shell.main`.
pub fn shell_id() -> Result<NodeId, RoofError> {
    ids::roof(SHELL, MAIN)
}

/// The trusses' build: one [`Truss`] per tower in seat order.
pub fn build_trusses(_inputs: &BuildInputs) -> BuildResult<Vec<Truss>> {
    unported(TRUSSES)
}

/// The band's build: the band and the heights.
pub fn build_band(_inputs: &BuildInputs) -> BuildResult<(RoofBand, RoofHeights)> {
    unported(BAND)
}

/// A tower's build.
pub fn build_tower(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<RoofTower> {
    unported(TOWER)
}

/// A tower's fin keep-outs (`fin`); its facts are the exposed footprint faces (P8's `FinFaces`).
pub fn build_fin(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(FIN)
}

/// A tower's slot keep-outs (`slot`).
pub fn build_slot(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(SLOT)
}

/// A tower's member keep-offs (`beam-gap`, `fixture`).
pub fn build_keepoff(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(KEEPOFF)
}

/// A tower's seat.
pub fn build_seat(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<Seat> {
    unported(SEAT)
}

/// The shell's data.
pub fn build_shell(_inputs: &BuildInputs) -> BuildResult<ShellData> {
    unported(SHELL)
}

/// `roof.trusses.main`: the archive's chords, then `consts`.
pub fn trusses_node(ctx: &NodeCtx, chords: &[SourceId], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary).sources(chords).sources(consts);
    element_node(ctx, TRUSSES, MAIN, inputs, build_trusses)
}

/// `roof.band.main`: the trusses, then `consts`.
pub fn band_node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary).node(&trusses_id()?)?.sources(consts);
    element_node(ctx, BAND, MAIN, inputs, build_band)
}

/// `roof.tower.<T>`: the joints, the tower's stone spec, the rig envelopes and the band.
pub fn tower_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::joints()?)?
        .node(&ids::stone_spec(t)?)?
        .node(&ids::rig_envelopes()?)?
        .node(&band_id()?)?;
    element_node(ctx, TOWER, ids::tower_key(t), inputs, move |i| build_tower(i, t))
}

/// `roof.fin.<T>`: the tower's stone spec and the band.
pub fn fin_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::stone_spec(t)?)?
        .node(&band_id()?)?;
    element_node(ctx, FIN, ids::tower_key(t), inputs, move |i| build_fin(i, t))
}

/// `roof.slot.<T>` or `roof.keepoff.<T>`: the tower's stone spec, the band and the tower.
fn band_keepout_node(ctx: &NodeCtx, kind: &'static str, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::stone_spec(t)?)?
        .node(&band_id()?)?
        .node(&tower_kind_id(TOWER, t)?)?;
    let build = if kind == SLOT { build_slot } else { build_keepoff };
    element_node(ctx, kind, ids::tower_key(t), inputs, move |i| build(i, t))
}

/// `roof.slot.<T>`.
pub fn slot_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    band_keepout_node(ctx, SLOT, t)
}

/// `roof.keepoff.<T>`.
pub fn keepoff_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    band_keepout_node(ctx, KEEPOFF, t)
}

/// `roof.seat.<T>`: the tower, the trusses, the band, the tower's slot and keep-offs, then `consts` (the Kit fields it reads).
pub fn seat_node(ctx: &NodeCtx, t: TowerKey, consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(TOWER, t)?)?
        .node(&trusses_id()?)?
        .node(&band_id()?)?
        .node(&tower_kind_id(SLOT, t)?)?
        .node(&tower_kind_id(KEEPOFF, t)?)?
        .sources(consts);
    element_node(ctx, SEAT, ids::tower_key(t), inputs, move |i| build_seat(i, t))
}

/// `roof.shell.main`: the seats in seat order, then `consts` (the Kit fields it reads).
pub fn shell_node(ctx: &NodeCtx, towers: &[TowerKey], consts: &[SourceId]) -> Result<Node, RoofError> {
    let seats = towers
        .iter()
        .map(|&t| tower_kind_id(SEAT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary).nodes(&seats)?.sources(consts);
    element_node(ctx, SHELL, MAIN, inputs, build_shell)
}
