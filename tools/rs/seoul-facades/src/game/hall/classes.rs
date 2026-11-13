//! The hall's class map: one entry per class of the table ([`ClassInfo`]), from its id to its finish, [`DetailLayer`],
//! role in play ([`RowFlags`]: collide and cast-shadow) and the shapes its rows take, read from the table's `classes`
//! (`docs/detail-notes/66/hall-park.md` section 9). Whether a class is built now is [`super::status`]'s, not the
//! table's.
//!
//! A class's finish is its `Kit.SeoulTowers.Finish` entry (`K:SeoulTowers.<fin>`), one the table's `FIN` draws. Its
//! layer is one of the hall's layers appended to `game::layers` for it, or the existing layer the note names
//! ([`LAYERS`]).

use std::collections::BTreeMap;

use seoul_core::finishes::FinishKey;
use serde::Deserialize;

use super::keys::ClassId;
use super::table::{Piece, data};
use crate::Result;
use crate::game::RowFlags;
use crate::game::junction::keys::PieceShape;
use crate::game::junction::table::Swatch;
use crate::game::layers::DetailLayer;
use crate::lower::finish::entry_finish;

/// The layers the table names, by the table's name for each (section 9).
pub const LAYERS: [(&str, DetailLayer); 16] = [
    ("HallFloor", DetailLayer::HallFloor),
    ("HallCourse", DetailLayer::HallCourse),
    ("HallBed", DetailLayer::HallBed),
    ("HallWater", DetailLayer::HallWater),
    ("HallColumn", DetailLayer::HallColumn),
    ("HallRing", DetailLayer::HallRing),
    ("HallDeck", DetailLayer::HallDeck),
    ("HallBoard", DetailLayer::HallBoard),
    ("HallRod", DetailLayer::HallRod),
    ("HallGuard", DetailLayer::HallGuard),
    ("HallRail", DetailLayer::HallRail),
    ("HallFrame", DetailLayer::HallFrame),
    ("HallGlow", DetailLayer::HallGlow),
    ("Seat", DetailLayer::Seat),
    ("FacadeTimber", DetailLayer::FacadeTimber),
    ("FacadeFrame", DetailLayer::FacadeFrame),
];

/// The hall's ranking of the layers it places (`game::layers::place_ranked`), nearest the shared plane first: the
/// cushions (the table's `Seat` class); the ground's thin build-up (floor, courses, beds, water), so it steps least,
/// with the invisible Seats after the cushions and stone benches they lie flush in, and the beds' edging
/// (`super::detail::edging`) before the beds, which step behind it; then the columns, the corridor and the fittings;
/// and the planting (`garden_fit`'s layers for the same parts) last.
pub const RANKING: [DetailLayer; 21] = [
    DetailLayer::Seat,
    DetailLayer::HallFloor,
    DetailLayer::HallCourse,
    DetailLayer::HallSeat,
    DetailLayer::HallEdging,
    DetailLayer::HallBed,
    DetailLayer::HallWater,
    DetailLayer::HallColumn,
    DetailLayer::HallRing,
    DetailLayer::FacadeTimber,
    DetailLayer::HallDeck,
    DetailLayer::HallBoard,
    DetailLayer::HallRod,
    DetailLayer::HallGuard,
    DetailLayer::HallRail,
    DetailLayer::HallFrame,
    DetailLayer::HallGlow,
    DetailLayer::FacadeFrame,
    DetailLayer::Planting,
    DetailLayer::Shrub,
    DetailLayer::Bloom,
];

/// A class as the file holds it.
#[derive(Deserialize)]
pub(super) struct ClassRow {
    /// Its id.
    pub id: String,
    /// Its name, in words.
    name: String,
    /// Its `Kit.SeoulTowers.Finish` entry.
    fin: String,
    /// Its layer.
    layer: String,
    /// Whether it collides.
    collide: bool,
    /// Whether it casts a shadow.
    shadow: bool,
    /// How many rows it has.
    count: usize,
}

/// One class of the table.
#[derive(Clone, Debug, PartialEq)]
pub struct ClassInfo {
    /// Its id.
    pub id: ClassId,
    /// Its name, in words.
    pub name: String,
    /// Its `Kit.SeoulTowers.Finish` entry.
    pub entry: String,
    /// Its finish, `K:SeoulTowers.<entry>` (`lower::finish::entry_finish`).
    pub finish: FinishKey,
    /// Its layer.
    pub layer: DetailLayer,
    /// Its role in play.
    pub flags: RowFlags,
    /// The shapes its rows take, in [`PieceShape`]'s order.
    pub shapes: Vec<PieceShape>,
    /// How many rows it has.
    pub count: usize,
}

/// The layer the table names `name`.
pub fn layer_named(name: &str) -> Result<DetailLayer> {
    LAYERS
        .iter()
        .find(|(n, _)| *n == name)
        .map(|(_, l)| *l)
        .ok_or_else(|| data(format!("no layer {name}")))
}

/// The class map of `rows` (the file's classes, in order), checked against the `pieces` and the finishes `fin`.
pub(super) fn class_map(rows: &[ClassRow], pieces: &[Piece], fin: &BTreeMap<String, Swatch>) -> Result<Vec<ClassInfo>> {
    rows.iter().map(|r| class(r, pieces, fin)).collect()
}

/// One class, checked: its finish is drawn, its layer known, and its rows number its count.
fn class(r: &ClassRow, pieces: &[Piece], fin: &BTreeMap<String, Swatch>) -> Result<ClassInfo> {
    let id = ClassId::parse(&r.id)?;
    if !fin.contains_key(&r.fin) {
        return Err(data(format!("{id}'s finish {} is not drawn", r.fin)));
    }
    let rows: Vec<&Piece> = pieces.iter().filter(|p| p.class == id).collect();
    if rows.len() != r.count {
        return Err(data(format!("{id} has {} rows, its count {}", rows.len(), r.count)));
    }
    let shapes = PieceShape::ALL
        .iter()
        .copied()
        .filter(|s| rows.iter().any(|p| p.shape == *s))
        .collect();
    Ok(ClassInfo {
        id,
        name: r.name.clone(),
        entry: r.fin.clone(),
        finish: entry_finish(&r.fin),
        layer: layer_named(&r.layer)?,
        flags: RowFlags {
            collide: r.collide,
            seat: false,
            shadow: r.shadow,
        },
        shapes,
        count: r.count,
    })
}
