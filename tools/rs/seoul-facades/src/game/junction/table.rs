//! The junction's table (b7's accepted design, `docs/detail-notes/66/facade-detail.md`; the user accepted it, brief 66
//! answer 20): [`DATA_FILE`], the artifact's embedded `DATA` (`docs/detail-notes/66/facade-detail.html` at 2035dfcfc,
//! named in the file's `source`) cut to what the build reads: every piece, the 64 lights, the classes, the finishes
//! (`FIN`) and the constants the pieces were made from (`K`). The build matches it piece for piece; where the note and
//! the table disagree, the table governs.
//!
//! [`table`] parses the embedded file once into [`JunctionTable`]: each piece typed ([`Piece`]: its class, element key,
//! shape, centre and size in the table's frame, yaw and lean, and whether a doorway replaces it), each light
//! ([`TableLight`]), and the class map ([`ClassInfo`], [`super::classes`]). The table's frame is J's: x the plate's
//! east, z its south, y studs over the street, the origin on GUST's axis; [`super::frame`] takes it to the plan.
//!
//! The loader checks what it parses: every class index, key, shape and phase names one this crate knows, every class's
//! rows number its `count`, only rows built now are replaced, and every light is a `kit:Soffit`
//! ([`super::lights::soffit_class`]).

use std::collections::BTreeMap;
use std::sync::OnceLock;

use serde::Deserialize;

use super::classes::{ClassInfo, ClassRow, class_map};
use super::keys::{ClassId, JunctionKey, Phase, PieceShape};
use super::lights::soffit_class;
use crate::{FacadeError, Result};

/// The data file, relative to the crate's folder.
pub const DATA_FILE: &str = "data/junction_pieces.json";
/// Its text, embedded (`build.rs` hashes it into the code fingerprint).
const DATA: &str = include_str!("../../../data/junction_pieces.json");
/// A row's `replaced` flag: kept, or a doorway replaces it.
const KEPT: u8 = 0;
const REPLACED: u8 = 1;

/// A finish's look as the table drew it (`FIN`): its material, colour and, for a clear finish, transparency and
/// reflectance. The build reads finishes from Kit; the table's are what Kit's must equal.
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct Swatch {
    /// The Enum.Material name (`context` for the building, which the table only draws).
    #[serde(rename = "m")]
    pub material: String,
    /// The colour, 0 to 255 a channel.
    #[serde(rename = "c")]
    pub colour: [u8; 3],
    /// The transparency, where the table gives one.
    #[serde(rename = "t", default)]
    pub transparency: Option<f64>,
    /// The reflectance, where the table gives one.
    #[serde(rename = "r", default)]
    pub reflectance: Option<f64>,
}

/// One piece of the table.
#[derive(Clone, Debug, PartialEq)]
pub struct Piece {
    /// Its class.
    pub class: ClassId,
    /// Its element key.
    pub key: JunctionKey,
    /// Its shape.
    pub shape: PieceShape,
    /// Its centre, J's frame.
    pub centre: [f64; 3],
    /// Its size: a box's along its yaw, up and across; an upright cylinder's diameter, height and diameter; a lying
    /// cylinder's diameter, diameter and length (along the across axis).
    pub size: [f64; 3],
    /// Its yaw, degrees, turning +x toward +z.
    pub yaw: f64,
    /// Its lean, degrees, about its across axis (the study's braces only).
    pub lean: f64,
    /// Whether a doorway replaces it (the 60 bay rows of section 9); a replaced row is not built.
    pub replaced: bool,
}

/// One light of the table: its element and where it hangs, J's frame (on a beam's underside).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TableLight {
    /// Its element.
    pub key: JunctionKey,
    /// Where it hangs.
    pub at: [f64; 3],
}

/// The table, parsed and checked.
#[derive(Clone, Debug, PartialEq)]
pub struct JunctionTable {
    /// The file's source: the artifact and its commit.
    pub source: String,
    /// The table's frame, in words.
    pub frame: String,
    /// The constants the pieces were made from, by name.
    pub k: BTreeMap<String, f64>,
    /// The finishes as drawn, by `Kit.SeoulTowers.Finish` entry.
    pub fin: BTreeMap<String, Swatch>,
    /// The class map, in the table's order.
    pub classes: Vec<ClassInfo>,
    /// Every piece, in the table's order.
    pub pieces: Vec<Piece>,
    /// Every light, in the table's order.
    pub lights: Vec<TableLight>,
}

impl JunctionTable {
    /// The class `id`'s entry.
    pub fn class(&self, id: ClassId) -> Result<&ClassInfo> {
        self.classes
            .iter()
            .find(|c| c.id == id)
            .ok_or_else(|| data(format!("no class {id}")))
    }

    /// The constant `name` the pieces were made from.
    pub fn k(&self, name: &str) -> Result<f64> {
        self.k.get(name).copied().ok_or_else(|| data(format!("no K.{name}")))
    }

    /// The pieces the build makes: every row of a class built now or with the doorways, less the rows a doorway
    /// replaces.
    pub fn built(&self) -> impl Iterator<Item = &Piece> {
        self.pieces
            .iter()
            .filter(|p| !p.replaced && self.class(p.class).is_ok_and(|c| c.phase != Phase::Fixed))
    }
}

/// A piece row as the file holds it: class index, key, shape, centre, size, yaw, lean, replaced.
type RawPiece = (usize, String, String, f64, f64, f64, f64, f64, f64, f64, f64, u8);

/// A light as the file holds it.
#[derive(Deserialize)]
struct RawLight {
    key: String,
    kind: String,
    at: [f64; 3],
}

/// The file as it is written.
#[derive(Deserialize)]
struct Raw {
    source: String,
    frame: String,
    #[serde(rename = "K")]
    k: BTreeMap<String, f64>,
    #[serde(rename = "FIN")]
    fin: BTreeMap<String, Swatch>,
    classes: Vec<ClassRow>,
    pieces: Vec<RawPiece>,
    lights: Vec<RawLight>,
}

/// The data file's error.
pub(super) fn data(detail: String) -> FacadeError {
    FacadeError::Data {
        file: DATA_FILE,
        detail,
    }
}

/// The embedded table, parsed and checked once.
pub fn table() -> Result<&'static JunctionTable> {
    static TABLE: OnceLock<Result<JunctionTable>> = OnceLock::new();
    TABLE.get_or_init(|| parse(DATA)).as_ref().map_err(Clone::clone)
}

/// `text` parsed and checked as the table (module doc).
pub fn parse(text: &str) -> Result<JunctionTable> {
    let raw: Raw = serde_json::from_str(text).map_err(|e| data(e.to_string()))?;
    let ids = raw
        .classes
        .iter()
        .map(|c| ClassId::parse(&c.id))
        .collect::<Result<Vec<_>>>()?;
    let pieces = raw.pieces.iter().map(|r| piece(r, &ids)).collect::<Result<Vec<_>>>()?;
    let classes = class_map(&raw.classes, &pieces, &raw.fin)?;
    for p in pieces.iter().filter(|p| p.replaced) {
        let phase = classes.iter().find(|c| c.id == p.class).map(|c| c.phase);
        if phase != Some(Phase::Now) {
            return Err(data(format!(
                "a {} row is replaced, which only rows built now are",
                p.class
            )));
        }
    }
    let soffit = soffit_class();
    let lights = raw
        .lights
        .iter()
        .map(|l| {
            if l.kind != soffit {
                return Err(data(format!("a light of kind {}, not {soffit}", l.kind)));
            }
            Ok(TableLight {
                key: JunctionKey::parse(&l.key)?,
                at: l.at,
            })
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(JunctionTable {
        source: raw.source,
        frame: raw.frame,
        k: raw.k,
        fin: raw.fin,
        classes,
        pieces,
        lights,
    })
}

/// A piece row typed.
fn piece(r: &RawPiece, ids: &[ClassId]) -> Result<Piece> {
    let (class, key, shape, cx, cy, cz, sx, sy, sz, yaw, lean, replaced) = r;
    let class = *ids
        .get(*class)
        .ok_or_else(|| data(format!("a row of class {class}, of {}", ids.len())))?;
    if ![KEPT, REPLACED].contains(replaced) {
        return Err(data(format!("a {class} row's replaced flag is {replaced}")));
    }
    Ok(Piece {
        class,
        key: JunctionKey::parse(key)?,
        shape: PieceShape::parse(shape)?,
        centre: [*cx, *cy, *cz],
        size: [*sx, *sy, *sz],
        yaw: *yaw,
        lean: *lean,
        replaced: *replaced == REPLACED,
    })
}
