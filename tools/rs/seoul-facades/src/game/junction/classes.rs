//! The junction's class map: one entry per class of the table ([`ClassInfo`]), from its id to its finish, phase,
//! [`DetailLayer`], role in play ([`RowFlags`]: collide and cast-shadow) and the shapes its rows take, read from the
//! table's `classes` (`docs/detail-notes/66/facade-detail.md` sections 3, 4, 6 and 9). The study's own classes (phase
//! `fixed`) have no layer and no flags: the crate lowers them already.
//!
//! A class's finish is its `Kit.SeoulTowers.Finish` entry (`K:SeoulTowers.<fin>`), one the table's `FIN` draws. Its
//! layer is one of the six facade layers appended to `game::layers` for it, or `JointStrip` for the kerb's joints
//! ([`LAYERS`]). Shape is a row's, not a class's: a class's rows mostly take one shape, but the beam stubs are boxes and
//! round ones (section 4, `stub`), so [`ClassInfo::shapes`] lists every shape its rows take.

use std::collections::BTreeMap;

use seoul_core::finishes::FinishKey;
use serde::Deserialize;

use super::keys::{ClassId, Phase, PieceShape};
use super::table::{Piece, Swatch, data};
use crate::Result;
use crate::game::RowFlags;
use crate::game::layers::DetailLayer;
use crate::lower::finish::entry_finish;

/// The layers the table names, by the table's name for each (section 6).
pub const LAYERS: [(&str, DetailLayer); 7] = [
    ("FacadePane", DetailLayer::FacadePane),
    ("FacadeFrame", DetailLayer::FacadeFrame),
    ("FacadeKerb", DetailLayer::FacadeKerb),
    ("FacadeTimber", DetailLayer::FacadeTimber),
    ("FacadeNode", DetailLayer::FacadeNode),
    ("FacadeCove", DetailLayer::FacadeCove),
    ("JointStrip", DetailLayer::JointStrip),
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
    /// Its phase.
    phase: String,
    /// Its layer (none for the study's own classes).
    #[serde(default)]
    layer: Option<String>,
    /// Whether it collides (none for the study's own classes).
    #[serde(default)]
    collide: Option<bool>,
    /// Whether it casts a shadow (none for the study's own classes).
    #[serde(default)]
    shadow: Option<bool>,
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
    /// Its phase.
    pub phase: Phase,
    /// Its `Kit.SeoulTowers.Finish` entry.
    pub entry: String,
    /// Its finish, `K:SeoulTowers.<entry>` (`lower::finish::entry_finish`).
    pub finish: FinishKey,
    /// Its layer: `None` for the study's own classes.
    pub layer: Option<DetailLayer>,
    /// Its role in play: `None` for the study's own classes.
    pub flags: Option<RowFlags>,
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

/// One class, checked: its finish is drawn, it has a layer and flags unless it is the study's own, and its rows
/// number its count.
fn class(r: &ClassRow, pieces: &[Piece], fin: &BTreeMap<String, Swatch>) -> Result<ClassInfo> {
    let id = ClassId::parse(&r.id)?;
    let phase = Phase::parse(&r.phase)?;
    if !fin.contains_key(&r.fin) {
        return Err(data(format!("{id}'s finish {} is not drawn", r.fin)));
    }
    let fixed = phase == Phase::Fixed;
    let (layer, flags) = match (&r.layer, r.collide, r.shadow) {
        (None, None, None) if fixed => (None, None),
        (Some(layer), Some(collide), Some(shadow)) if !fixed => (
            Some(layer_named(layer)?),
            Some(RowFlags {
                collide,
                seat: false,
                shadow,
            }),
        ),
        _ => return Err(data(format!("{id}: a layer and flags only, and always, off the study"))),
    };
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
        phase,
        entry: r.fin.clone(),
        finish: entry_finish(&r.fin),
        layer,
        flags,
        shapes,
        count: r.count,
    })
}
