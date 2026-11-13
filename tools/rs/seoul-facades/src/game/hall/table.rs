//! The hall and park's table (gust-hall's design, `docs/detail-notes/66/hall-park.md`): [`DATA_FILE`], the artifact's
//! embedded `HALL` (`docs/detail-notes/66/hall-park.html` at the commit the file's `source` names) as
//! `src/bin/hall_table.rs` cuts it: the constants (`K`), the finishes as drawn (`FIN`), the classes, the plant kinds,
//! the keep-outs, every piece, planting placement, Seat and light, the page's own counts (`perKey`, `totals`), and the
//! two of its checks the junction's build reads with the hall built: the facade rows its balcony openings cut
//! ([`FacadeCut`], `facadeCut`) and the Soffit lights its east columns take out ([`LightOut`],
//! `acceptedLightsInColumns`). The build matches it piece for piece; where the note and the table disagree, the table
//! governs.
//!
//! [`table`] parses the embedded file once into [`HallTable`]. Its frame is J's, the facade table's
//! (`game::junction::frame`): x the plate's east, z its south, y studs over the street, the origin on GUST's axis.
//!
//! The loader checks what it parses: every class, key, shape, plant kind, light kind and keep-out names one this crate
//! knows; every class's finish is drawn and its layer known; a piece is a box or an upright cylinder; and the table's
//! own counts hold: each class's rows number its `count`, each key's rows by class are its `perKey`, and the pieces,
//! placements, Seats, lights and plants by kind number their `totals`.

use std::collections::BTreeMap;
use std::sync::OnceLock;

use seoul_core::rows::names::LIGHT_KIT;
use serde::Deserialize;

use super::classes::{ClassInfo, ClassRow, class_map};
use super::keys::{ClassId, HallKey, KeepId, LightKind, PlantKind};
use crate::game::junction::keys::{JunctionKey, PieceShape};
use crate::game::junction::table::Swatch;
use crate::{FacadeError, Result};

/// The data file, relative to the crate's folder.
pub const DATA_FILE: &str = "data/hall_pieces.json";
/// Its text, embedded (`build.rs` hashes it into the code fingerprint).
const DATA: &str = include_str!("../../../data/hall_pieces.json");

/// One piece of the table.
#[derive(Clone, Debug, PartialEq)]
pub struct Piece {
    /// Its class.
    pub class: ClassId,
    /// Its element key.
    pub key: HallKey,
    /// Its shape: a box or an upright cylinder.
    pub shape: PieceShape,
    /// Its centre, J's frame.
    pub centre: [f64; 3],
    /// Its size: a box's along its yaw, up and across; an upright cylinder's diameter, height and diameter.
    pub size: [f64; 3],
    /// Its yaw, degrees, turning +x toward +z.
    pub yaw: f64,
}

/// A planting placement: its kind, element, foot (on its ground), height over the foot and spread (its mass's radius
/// across the ground).
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct Plant {
    /// Its kind.
    #[serde(deserialize_with = "plant_kind")]
    pub kind: PlantKind,
    /// Its element key.
    #[serde(deserialize_with = "key")]
    pub key: HallKey,
    /// Its foot, J's frame.
    pub at: [f64; 3],
    /// Its height over the foot.
    pub h: f64,
    /// Its spread.
    pub r: f64,
}

/// A Seat: its element, the middle of its top (on its host's top), the class of the piece it is on and the way its
/// sitter looks, a yaw in degrees as a piece's (`None` where the table gives none: building it is an error).
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct SeatRow {
    /// Its element key.
    #[serde(deserialize_with = "key")]
    pub key: HallKey,
    /// The middle of its top, J's frame.
    pub at: [f64; 3],
    /// The class of its host.
    #[serde(deserialize_with = "class_id")]
    pub on: ClassId,
    /// The sitter's look, degrees, turning +x toward +z.
    #[serde(default)]
    pub facing: Option<f64>,
}

/// One light: its kind, its element and where it sits (on or in its host piece).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TableLight {
    /// Its kind.
    pub kind: LightKind,
    /// Its element key.
    pub key: HallKey,
    /// Where it sits, J's frame.
    pub at: [f64; 3],
}

/// A keep-out: a box square to J's axes, reserved before anything is placed.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Keep {
    /// Its name.
    pub id: KeepId,
    /// Its low corner, J's frame.
    pub lo: [f64; 3],
    /// Its high corner.
    pub hi: [f64; 3],
}

/// A plant kind's row (`plantKinds`): what each placement is built as.
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct PlantKindRow {
    /// Its name, in words.
    pub name: String,
    /// The parts one placement makes.
    pub parts: usize,
    /// Its `Kit.SeoulTowers.Finish` entries, comma-separated, in the order the kind's builder reads them.
    pub finish: String,
    /// What collides: `yes`, `no`, or one role (`trunk`, `culms`).
    pub collide: String,
    /// The constructor the design names, in words.
    #[serde(rename = "as")]
    pub built_as: String,
}

impl PlantKindRow {
    /// Its finish entries, in order.
    #[must_use]
    pub fn finishes(&self) -> Vec<&str> {
        self.finish.split(',').map(str::trim).collect()
    }
}

/// A row of the junction's table the hall's balcony openings cut (`facadeCut`): its row and the centre and size the
/// hall's page read there, which the junction's table must still hold (`game::junction::table`).
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
pub struct FacadeCut {
    /// Its row in the junction's table.
    pub row: usize,
    /// Its centre, J's frame.
    pub centre: [f64; 3],
    /// Its size.
    pub size: [f64; 3],
}

/// A Soffit light of the junction's table the hall's east columns take out (`acceptedLightsInColumns`): its element
/// and where it hangs, J's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LightOut {
    /// Its element.
    pub key: JunctionKey,
    /// Where it hangs.
    pub at: [f64; 3],
}

/// A taken-out light as the file holds it.
#[derive(Deserialize)]
struct RawLightOut {
    key: String,
    at: [f64; 3],
}

/// The page's own counts the loader checks (`totals`).
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct Totals {
    /// The pieces.
    pub pieces: usize,
    /// The planting placements.
    pub plants: usize,
    /// The Seats.
    pub seats: usize,
    /// The lights.
    pub lights: usize,
    /// The planting's parts.
    #[serde(rename = "plantParts")]
    pub plant_parts: usize,
    /// The placements by kind.
    #[serde(rename = "plantCount")]
    pub plant_count: BTreeMap<String, usize>,
}

/// The table, parsed and checked.
#[derive(Clone, Debug, PartialEq)]
pub struct HallTable {
    /// The file's source: the artifact and its commit.
    pub source: String,
    /// The table's frame, in words.
    pub frame: String,
    /// The constants the pieces were made from, by name.
    pub k: BTreeMap<String, serde_json::Value>,
    /// The finishes as drawn, by `Kit.SeoulTowers.Finish` entry.
    pub fin: BTreeMap<String, Swatch>,
    /// The class map, in the table's order.
    pub classes: Vec<ClassInfo>,
    /// The plant kinds.
    pub plant_kinds: BTreeMap<PlantKind, PlantKindRow>,
    /// The keep-outs.
    pub keep: Vec<Keep>,
    /// Every piece, in the table's order.
    pub pieces: Vec<Piece>,
    /// Every planting placement, in the table's order.
    pub plants: Vec<Plant>,
    /// Every Seat, in the table's order.
    pub seats: Vec<SeatRow>,
    /// Every light, in the table's order.
    pub lights: Vec<TableLight>,
    /// The page's counts.
    pub totals: Totals,
    /// The junction's rows the balcony openings cut.
    pub facade_cut: Vec<FacadeCut>,
    /// The junction's Soffit lights the east columns take out.
    pub lights_out: Vec<LightOut>,
}

impl HallTable {
    /// The class `id`'s entry.
    pub fn class(&self, id: ClassId) -> Result<&ClassInfo> {
        self.classes
            .iter()
            .find(|c| c.id == id)
            .ok_or_else(|| data(format!("no class {id}")))
    }

    /// The constant `name`, a number.
    pub fn k(&self, name: &str) -> Result<f64> {
        self.k
            .get(name)
            .and_then(serde_json::Value::as_f64)
            .ok_or_else(|| data(format!("no number K.{name}")))
    }

    /// The plant kind `kind`'s row.
    pub fn plant_kind(&self, kind: PlantKind) -> Result<&PlantKindRow> {
        self.plant_kinds
            .get(&kind)
            .ok_or_else(|| data(format!("no plant kind {kind}")))
    }
}

/// A piece row as the file holds it: class index, key, shape, centre, size, yaw.
type RawPiece = (usize, String, String, f64, f64, f64, f64, f64, f64, f64);

/// A light as the file holds it.
#[derive(Deserialize)]
struct RawLight {
    kind: String,
    key: String,
    at: [f64; 3],
}

/// A keep-out as the file holds it.
#[derive(Deserialize)]
struct RawKeep {
    name: String,
    x0: f64,
    x1: f64,
    y0: f64,
    y1: f64,
    z0: f64,
    z1: f64,
}

/// The file as it is written.
#[derive(Deserialize)]
struct Raw {
    source: String,
    frame: String,
    #[serde(rename = "K")]
    k: BTreeMap<String, serde_json::Value>,
    #[serde(rename = "FIN")]
    fin: BTreeMap<String, Swatch>,
    classes: Vec<ClassRow>,
    #[serde(rename = "plantKinds")]
    plant_kinds: BTreeMap<String, PlantKindRow>,
    keep: Vec<RawKeep>,
    pieces: Vec<RawPiece>,
    plants: Vec<Plant>,
    seats: Vec<SeatRow>,
    lights: Vec<RawLight>,
    #[serde(rename = "perKey")]
    per_key: BTreeMap<String, BTreeMap<String, usize>>,
    totals: Totals,
    #[serde(rename = "facadeCut")]
    facade_cut: Vec<FacadeCut>,
    #[serde(rename = "acceptedLightsInColumns")]
    lights_out: Vec<RawLightOut>,
}

/// A key field, parsed.
fn key<'de, D: serde::Deserializer<'de>>(d: D) -> std::result::Result<HallKey, D::Error> {
    let text = String::deserialize(d)?;
    HallKey::parse(&text).map_err(serde::de::Error::custom)
}

/// A plant kind field, parsed.
fn plant_kind<'de, D: serde::Deserializer<'de>>(d: D) -> std::result::Result<PlantKind, D::Error> {
    let text = String::deserialize(d)?;
    PlantKind::parse(&text).map_err(serde::de::Error::custom)
}

/// A class field, parsed.
fn class_id<'de, D: serde::Deserializer<'de>>(d: D) -> std::result::Result<ClassId, D::Error> {
    let text = String::deserialize(d)?;
    ClassId::parse(&text).map_err(serde::de::Error::custom)
}

/// The data file's error.
pub(super) fn data(detail: String) -> FacadeError {
    FacadeError::Data {
        file: DATA_FILE,
        detail,
    }
}

/// The embedded table, parsed and checked once.
pub fn table() -> Result<&'static HallTable> {
    static TABLE: OnceLock<Result<HallTable>> = OnceLock::new();
    TABLE.get_or_init(|| parse(DATA)).as_ref().map_err(Clone::clone)
}

/// `text` parsed and checked as the table (module doc).
pub fn parse(text: &str) -> Result<HallTable> {
    let raw: Raw = serde_json::from_str(text).map_err(|e| data(e.to_string()))?;
    let ids = raw
        .classes
        .iter()
        .map(|c| ClassId::parse(&c.id))
        .collect::<Result<Vec<_>>>()?;
    let pieces = raw.pieces.iter().map(|r| piece(r, &ids)).collect::<Result<Vec<_>>>()?;
    let classes = class_map(&raw.classes, &pieces, &raw.fin)?;
    let plant_kinds = raw
        .plant_kinds
        .into_iter()
        .map(|(k, row)| Ok((PlantKind::parse(&k)?, row)))
        .collect::<Result<BTreeMap<_, _>>>()?;
    let lights = raw.lights.iter().map(light).collect::<Result<Vec<_>>>()?;
    let keep = raw
        .keep
        .iter()
        .map(|k| {
            Ok(Keep {
                id: KeepId::parse(&k.name)?,
                lo: [k.x0, k.y0, k.z0],
                hi: [k.x1, k.y1, k.z1],
            })
        })
        .collect::<Result<Vec<_>>>()?;
    let t = HallTable {
        source: raw.source,
        frame: raw.frame,
        k: raw.k,
        fin: raw.fin,
        classes,
        plant_kinds,
        keep,
        pieces,
        plants: raw.plants,
        seats: raw.seats,
        lights,
        totals: raw.totals,
        facade_cut: raw.facade_cut,
        lights_out: raw
            .lights_out
            .iter()
            .map(|l| {
                Ok(LightOut {
                    key: JunctionKey::parse(&l.key)?,
                    at: l.at,
                })
            })
            .collect::<Result<Vec<_>>>()?,
    };
    counts(&t, &raw.per_key)?;
    Ok(t)
}

/// A piece row typed: a box or an upright cylinder.
fn piece(r: &RawPiece, ids: &[ClassId]) -> Result<Piece> {
    let (class, key, shape, cx, cy, cz, sx, sy, sz, yaw) = r;
    let class = *ids
        .get(*class)
        .ok_or_else(|| data(format!("a row of class {class}, of {}", ids.len())))?;
    let shape = PieceShape::parse(shape)?;
    if shape == PieceShape::CylN {
        return Err(data(format!(
            "a {class} row lies along its across axis, which no hall piece does"
        )));
    }
    Ok(Piece {
        class,
        key: HallKey::parse(key)?,
        shape,
        centre: [*cx, *cy, *cz],
        size: [*sx, *sy, *sz],
        yaw: *yaw,
    })
}

/// A light row typed: its class is `kit:<kind>`.
fn light(l: &RawLight) -> Result<TableLight> {
    let kind = l
        .kind
        .strip_prefix(LIGHT_KIT)
        .ok_or_else(|| data(format!("a light of class {}, not {LIGHT_KIT}<kind>", l.kind)))?;
    Ok(TableLight {
        kind: LightKind::parse(kind)?,
        key: HallKey::parse(&l.key)?,
        at: l.at,
    })
}

/// The table's own counts hold (module doc).
fn counts(t: &HallTable, per_key: &BTreeMap<String, BTreeMap<String, usize>>) -> Result<()> {
    let mut by_key: BTreeMap<String, BTreeMap<String, usize>> = BTreeMap::new();
    for p in &t.pieces {
        *by_key
            .entry(p.key.to_string())
            .or_default()
            .entry(p.class.to_string())
            .or_default() += 1;
    }
    if &by_key != per_key {
        return Err(data(
            "the pieces by key and class are not the table's perKey".to_owned(),
        ));
    }
    let tt = &t.totals;
    let pairs = [
        ("pieces", t.pieces.len(), tt.pieces),
        ("plants", t.plants.len(), tt.plants),
        ("seats", t.seats.len(), tt.seats),
        ("lights", t.lights.len(), tt.lights),
    ];
    for (what, have, total) in pairs {
        if have != total {
            return Err(data(format!("{have} {what}, its totals {total}")));
        }
    }
    let mut by_kind: BTreeMap<String, usize> = BTreeMap::new();
    for p in &t.plants {
        t.plant_kind(p.kind)?;
        *by_kind.entry(p.kind.to_string()).or_default() += 1;
    }
    if by_kind != tt.plant_count {
        return Err(data("the placements by kind are not the table's plantCount".to_owned()));
    }
    Ok(())
}
