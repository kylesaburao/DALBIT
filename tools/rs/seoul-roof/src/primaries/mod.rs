//! The Roof's primaries (package P8): the trusses and band (layer 1, which Production's rig envelopes read), and in
//! layer 2 each tower as the Roof reads it, the keep-outs at the towers (`slot`, `beam-gap`, `fixture`), each seat and
//! the shell's data. Each node declares the source items it reads: the archive's chords, the frames' datum items
//! (`seoul_core::sources::frames_inputs`) and, for the shell, the seat's SHOE_DEPTH (`datum.TIER` and `kit.Detail.GLASS_T`); the datum constants are code.
//!
//! The rules, one module each: [`trusses`], [`band`] (and the seats' heights), [`tower`], [`slot`], [`keepoff`],
//! [`seat`] (with [`edge`], the tower edge chain), [`shell`]; their geometry: [`offset`] (a polygon offset with its
//! arcs as circumscribed chords), [`envelope`] (the near side seen from the root) and [`plan`] (the Python's ray
//! helpers).

pub mod band;
pub mod edge;
pub mod envelope;
pub mod error;
pub mod keepoff;
pub mod offset;
pub mod plan;
pub mod seat;
pub mod shell;
pub mod slot;
pub mod tower;
pub mod trusses;

use datum::Item;
use geom::Vec2;
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, SourceId};
use keepout::KeepOut;
use seoul_core::ElementId;
use seoul_core::archive::Object;
use seoul_core::consts::kit_refs::GLASS_T_PATH;
use seoul_core::consts::seat::shoe_depth;
use seoul_core::element::ElementRows;
use seoul_core::facts::joint::Joint;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::shell::{Seat, ShellData};
use seoul_core::facts::stone::TowerStoneSpec;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{RoofBand, RoofHeights, RoofTower, Truss};
use seoul_core::frames::ROOT_XY;
use seoul_core::sources::{ARCHIVE_SOURCE, datum_item, frames_from, frames_inputs, kit_number_from, kit_path};
use serde::de::DeserializeOwned;

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{BAND, KEEPOFF, Layer, SEAT, SHELL, SLOT, TOWER, TRUSSES};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::error::PrimaryError;
use crate::primaries::slot::SlotLines;

/// Where a chord read as a source is said to come from when its line doesn't parse.
const CHORD_PLACE: &str = "roof.trusses";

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

/// `roof.keepoff.<T>`'s facts: none, its output is its keep-outs (`ElementOut<KeepOffFacts>`, which the spine curve
/// reads).
pub type KeepOffFacts = ();

/// `roof.shell.main`.
pub fn shell_id() -> Result<NodeId, RoofError> {
    ids::roof(SHELL, MAIN)
}

/// The stage's centre in plan (`ctx.root`'s x and y).
#[must_use]
pub fn root() -> Vec2 {
    Vec2::new(ROOT_XY.0, ROOT_XY.1)
}

/// Node `id`'s output, read from a node of `layer`.
fn read_in<T: DeserializeOwned>(layer: Layer, i: &BuildInputs, id: &NodeId) -> Result<T, BuildError> {
    i.get(&ids::link(layer, id)?)
}

/// Node `id`'s output, read from a primary.
fn read<T: DeserializeOwned>(i: &BuildInputs, id: &NodeId) -> Result<T, BuildError> {
    read_in(Layer::Primary, i, id)
}

/// A Roof node's facts, read from a primary.
fn facts<F: DeserializeOwned>(i: &BuildInputs, id: &NodeId) -> Result<F, BuildError> {
    Ok(read::<ElementOut<F>>(i, id)?.facts)
}

/// The output of `kind.key`: no rows, its keep-outs and facts.
fn out<F>(kind: &str, key: &str, keep_outs: Vec<KeepOut>, facts: F) -> BuildResult<F> {
    let id = ids::roof(kind, key)?;
    let element = ElementId::new(id.as_str()).map_err(RoofError::from)?;
    Ok(ElementOut {
        rows: ElementRows::new(element),
        keep_outs,
        facts,
        layout: (),
    })
}

/// A primary's error as a build's.
fn failed(e: PrimaryError) -> BuildError {
    RoofError::from(e).into()
}

/// The trusses' build: the chord objects (`archive.<id>` sources), then the frames; the trusses in the archive's
/// order ([`trusses::trusses`]).
pub fn build_trusses(i: &BuildInputs, chords: &[SourceId]) -> BuildResult<Vec<Truss>> {
    let objects = chords
        .iter()
        .map(|s| {
            let line: String = i.source(s)?;
            Object::parse(&line, CHORD_PLACE).map_err(|e| BuildError::failed(e.to_string()))
        })
        .collect::<Result<Vec<_>, _>>()?;
    let f = frames_from(i)?;
    out(
        TRUSSES,
        MAIN,
        Vec::new(),
        trusses::trusses(&f, &objects).map_err(failed)?,
    )
}

/// The band's build: the band and the heights ([`band::band`]).
pub fn build_band(i: &BuildInputs) -> BuildResult<(RoofBand, RoofHeights)> {
    let ts: Vec<Truss> = read_in::<ElementOut<Vec<Truss>>>(Layer::Interface, i, &trusses_id()?)?.facts;
    let f = frames_from(i)?;
    out(BAND, MAIN, Vec::new(), band::band(&f, &ts).map_err(failed)?)
}

/// A tower's build ([`tower::roof_tower`]), its stone the evaluator's.
pub fn build_tower(i: &BuildInputs, t: TowerKey) -> BuildResult<RoofTower> {
    let joints: Vec<Joint> = read(i, &ids::joints()?)?;
    let spec: TowerStoneSpec = read(i, &ids::stone_spec(t)?)?;
    let envelopes: Vec<RigEnvelope> = read(i, &ids::rig_envelopes()?)?;
    let (band, _): (RoofBand, RoofHeights) = facts(i, &band_id()?)?;
    let stone = |z: f64| Ok(seoul_towerkit::stone_at(&spec, root(), z)?);
    let tower = tower::roof_tower(t, &joints, &envelopes, band, root(), &stone).map_err(failed)?;
    out(TOWER, t.key(), Vec::new(), tower)
}

/// A seat's heights for `tower`, from the trusses and the frames.
fn seat_frame(i: &BuildInputs, tower: &RoofTower) -> Result<band::SeatFrame, BuildError> {
    let ts: Vec<Truss> = facts(i, &trusses_id()?)?;
    band::seat_frame(&frames_from(i)?, &ts, tower.bearing).map_err(failed)
}

/// A tower's slot ([`slot`]): its seat lines through the seat's band and their `slot` keep-outs.
pub fn build_slot(i: &BuildInputs, t: TowerKey) -> BuildResult<SlotLines> {
    let spec: TowerStoneSpec = read(i, &ids::stone_spec(t)?)?;
    let tower: RoofTower = facts(i, &tower_kind_id(TOWER, t)?)?;
    let frame = seat_frame(i, &tower)?;
    let outline_at = |z: f64| seat::seat_line(&spec, root(), z);
    let lines = slot::slot_lines(frame.band, &outline_at).map_err(failed)?;
    let keep = slot::keep_outs(&tower_kind_id(SLOT, t)?, &lines)?;
    out(SLOT, t.key(), keep, lines)
}

/// A tower's member keep-outs ([`keepoff`]): `beam-gap` over the seat's band members and `fixture` over all the
/// tower's exposed members; no facts ([`KeepOffFacts`]).
pub fn build_keepoff(i: &BuildInputs, t: TowerKey) -> BuildResult<KeepOffFacts> {
    let tower: RoofTower = facts(i, &tower_kind_id(TOWER, t)?)?;
    let lines: SlotLines = facts(i, &tower_kind_id(SLOT, t)?)?;
    let offs = keepoff::keep_offs(&tower.members, lines.band, &lines.outlines);
    let keep = keepoff::keep_outs(&tower_kind_id(KEEPOFF, t)?, &tower.members, &offs, lines.band)?;
    out(KEEPOFF, t.key(), keep, ())
}

/// A tower's seat ([`seat::seat`]).
pub fn build_seat(i: &BuildInputs, t: TowerKey) -> BuildResult<Seat> {
    let tower: RoofTower = facts(i, &tower_kind_id(TOWER, t)?)?;
    let frame = seat_frame(i, &tower)?;
    let lines: SlotLines = facts(i, &tower_kind_id(SLOT, t)?)?;
    let offs = keepoff::keep_offs(&tower.members, lines.band, &lines.outlines);
    let spec: TowerStoneSpec = read(i, &ids::stone_spec(t)?)?;
    let outline_at = |z: f64| seat::seat_line(&spec, root(), z);
    let s = seat::seat(&tower, &frame, root(), &outline_at, &lines, &offs).map_err(failed)?;
    out(SEAT, t.key(), Vec::new(), s)
}

/// The shell's build: the seats, then the frames and the seat's SHOE_DEPTH.
pub fn build_shell(i: &BuildInputs, towers: &[TowerKey]) -> BuildResult<ShellData> {
    let seats = towers
        .iter()
        .map(|&t| facts::<Seat>(i, &tower_kind_id(SEAT, t)?))
        .collect::<Result<Vec<_>, _>>()?;
    let f = frames_from(i)?;
    let depth = shoe_depth(datum::TIER.glass_in, kit_number_from(i, &GLASS_T_PATH)?);
    let data = shell::shell(root(), seats, shell::params(&f, depth)).map_err(failed)?;
    out(SHELL, MAIN, Vec::new(), data)
}

/// The frames' datum items as source ids.
fn frame_sources() -> Result<Vec<SourceId>, RoofError> {
    Ok(frames_inputs()?
        .into_iter()
        .filter_map(|i| match i {
            InputId::Source(s) => Some(s),
            InputId::Node(_) => None,
        })
        .collect())
}

/// `roof.trusses.main`: the archive's chords (`archive.<id>`, in the archive's id order), then the frames.
pub fn trusses_node(ctx: &NodeCtx, chords: &[SourceId]) -> Result<Node, RoofError> {
    if let Some(bad) = chords.iter().find(|s| !s.as_str().starts_with(ARCHIVE_SOURCE)) {
        return Err(RoofError::Name(format!("{bad} isn't an archive object")));
    }
    let inputs = Inputs::new(Layer::Interface).sources(chords).sources(&frame_sources()?);
    let chords = chords.to_vec();
    element_node(ctx, TRUSSES, MAIN, inputs, move |i| build_trusses(i, &chords))
}

/// `roof.band.main`: the trusses, then the frames.
pub fn band_node(ctx: &NodeCtx) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&trusses_id()?)?
        .sources(&frame_sources()?);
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

/// `roof.slot.<T>`: the tower's stone spec, the tower, the trusses, then the frames.
pub fn slot_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::stone_spec(t)?)?
        .node(&tower_kind_id(TOWER, t)?)?
        .node(&trusses_id()?)?
        .sources(&frame_sources()?);
    element_node(ctx, SLOT, ids::tower_key(t), inputs, move |i| build_slot(i, t))
}

/// `roof.keepoff.<T>`: the tower and its slot.
pub fn keepoff_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(TOWER, t)?)?
        .node(&tower_kind_id(SLOT, t)?)?;
    element_node(ctx, KEEPOFF, ids::tower_key(t), inputs, move |i| build_keepoff(i, t))
}

/// `roof.seat.<T>`: the tower, the trusses, the tower's slot (its keep-off polygons are the same pure function of
/// the tower and slot as the keep-off node's, [`keepoff::keep_offs`]), its stone spec, then the frames.
pub fn seat_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&tower_kind_id(TOWER, t)?)?
        .node(&trusses_id()?)?
        .node(&tower_kind_id(SLOT, t)?)?
        .node(&ids::stone_spec(t)?)?
        .sources(&frame_sources()?);
    element_node(ctx, SEAT, ids::tower_key(t), inputs, move |i| build_seat(i, t))
}

/// `roof.shell.main`: the seats in seat order, then the frames, `datum.TIER` and `kit.Detail.GLASS_T`.
pub fn shell_node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let seats = towers
        .iter()
        .map(|&t| tower_kind_id(SEAT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .nodes(&seats)?
        .sources(&frame_sources()?)
        .sources(&[datum_item(&Item::Tier.name())?, kit_path(&GLASS_T_PATH)?]);
    let towers = towers.to_vec();
    element_node(ctx, SHELL, MAIN, inputs, move |i| build_shell(i, &towers))
}
