//! The seokdeung, the stone lantern (`Hall.luau` `seokdeung`, G5): a base, a shaft, a platform, a firebox of four
//! corner posts round its glowing core with the core's `Seokdeung` light, the eave, the roof's upper step and the
//! finial, all square on one upright axis. Players may stand on it, as the house's; the core is lit decor.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;

use super::lights::{KitLight, hang, square};
use super::{Frame, HALF, Layer, PROP, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::study::PieceTag;

/// The light kind in the core (`Kit.Light.Seokdeung`).
const KIND: &str = "Seokdeung";
/// The house's channel lanterns (`Kit.Plan.CHANNEL_LANTERNS`), plan rects `{x0, y0, x1, y1}`; the first one's side is
/// the house's base side (`Hall.seokdeung`'s `SEOK_SIDE`).
const CHANNEL_LANTERNS: [&str; 2] = ["Plan", "CHANNEL_LANTERNS"];
/// The first lantern, and its rect's x0 and x1 (Luau's list indices).
const FIRST: &str = "1";
const X0: &str = "1";
const X1: &str = "3";
/// `Kit.Detail.SEOK_*`.
const BASE_TOP: [&str; 2] = ["Detail", "SEOK_BASE_TOP"];
const SHAFT: [&str; 2] = ["Detail", "SEOK_SHAFT"];
const SHAFT_TOP: [&str; 2] = ["Detail", "SEOK_SHAFT_TOP"];
const DECK: [&str; 2] = ["Detail", "SEOK_DECK"];
const DECK_T: [&str; 2] = ["Detail", "SEOK_DECK_T"];
const POST: [&str; 2] = ["Detail", "SEOK_POST"];
const BOX_H: [&str; 2] = ["Detail", "SEOK_BOX_H"];
const CORE: [&str; 2] = ["Detail", "SEOK_CORE"];
const EAVE: [&str; 2] = ["Detail", "SEOK_EAVE"];
const EAVE_T: [&str; 2] = ["Detail", "SEOK_EAVE_T"];
const ROOF: [&str; 2] = ["Detail", "SEOK_ROOF"];
const ROOF_T: [&str; 2] = ["Detail", "SEOK_ROOF_T"];
const FINIAL: [&str; 2] = ["Detail", "SEOK_FINIAL"];
const FINIAL_H: [&str; 2] = ["Detail", "SEOK_FINIAL_H"];
/// The firebox's corners, each way from the middle.
const SIDES: [f64; 2] = [-1.0, 1.0];

/// The seokdeung's values (`Kit.Detail.SEOK_*`, heights over its floor), studs, and its light.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SeokdeungValues {
    /// The house's base side (`Kit.Plan.CHANNEL_LANTERNS`' first rect's width).
    pub side: f64,
    /// `SEOK_BASE_TOP`: the base's top.
    pub base_top: f64,
    /// `SEOK_SHAFT`: the shaft's side.
    pub shaft: f64,
    /// `SEOK_SHAFT_TOP`: the shaft's top.
    pub shaft_top: f64,
    /// `SEOK_DECK`: the platform's side.
    pub deck: f64,
    /// `SEOK_DECK_T`: the platform's thickness.
    pub deck_t: f64,
    /// `SEOK_POST`: a firebox post's side.
    pub post: f64,
    /// `SEOK_BOX_H`: the firebox's height.
    pub box_h: f64,
    /// `SEOK_CORE`: the glowing core's side.
    pub core: f64,
    /// `SEOK_EAVE`: the eave's side.
    pub eave: f64,
    /// `SEOK_EAVE_T`: the eave's thickness.
    pub eave_t: f64,
    /// `SEOK_ROOF`: the roof's upper step's side.
    pub roof: f64,
    /// `SEOK_ROOF_T`: its thickness.
    pub roof_t: f64,
    /// `SEOK_FINIAL`: the finial's side.
    pub finial: f64,
    /// `SEOK_FINIAL_H`: its height.
    pub finial_h: f64,
    /// The core's light.
    pub light: KitLight,
}

impl SeokdeungValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let [table, key] = CHANNEL_LANTERNS;
        let corner = |i: &'static str| [table, key, FIRST, i];
        let paths = [
            BASE_TOP, SHAFT, SHAFT_TOP, DECK, DECK_T, POST, BOX_H, CORE, EAVE, EAVE_T, ROOF, ROOF_T, FINIAL, FINIAL_H,
        ];
        print = print.fingerprint(&kit.fingerprint(&CHANNEL_LANTERNS)?);
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let (light, print) = KitLight::read(kit, KIND, print)?;
        let values = Self {
            side: kit.number(&corner(X1))? - kit.number(&corner(X0))?,
            base_top: kit.number(&BASE_TOP)?,
            shaft: kit.number(&SHAFT)?,
            shaft_top: kit.number(&SHAFT_TOP)?,
            deck: kit.number(&DECK)?,
            deck_t: kit.number(&DECK_T)?,
            post: kit.number(&POST)?,
            box_h: kit.number(&BOX_H)?,
            core: kit.number(&CORE)?,
            eave: kit.number(&EAVE)?,
            eave_t: kit.number(&EAVE_T)?,
            roof: kit.number(&ROOF)?,
            roof_t: kit.number(&ROOF_T)?,
            finial: kit.number(&FINIAL)?,
            finial_h: kit.number(&FINIAL_H)?,
            light,
        };
        Ok((values, print))
    }
}

/// The seokdeung's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct SeokdeungFinish {
    /// Its stone, every part but the core (the house's `Kit.Finish.Seokdeung`).
    pub stone: FinishKey,
    /// The glowing core (the house's `Glow`).
    pub fire: FinishKey,
}

/// A seokdeung (`Hall.luau` `seokdeung`) on the frame's origin, its heights over the frame's floor: a base `side`
/// square from `bed` (local z: 0 on the floor, below it in a basin) up to [`SeokdeungValues::base_top`]; the shaft to
/// [`SeokdeungValues::shaft_top`]; the platform; the firebox, four [`SeokdeungValues::post`] posts at the corners of
/// the [`SeokdeungValues::core`] core, which carries the `Seokdeung` light; the eave, the roof's step and the finial.
/// Eleven parts, the core lit decor and the rest solid. [`SeokdeungValues::side`] is the house's base.
pub fn seokdeung(
    frame: &Frame,
    side: f64,
    bed: f64,
    finish: &SeokdeungFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let mut lay = Layer::new(frame, source, v);
    lay_seokdeung(&mut lay, side, 0.0, bed, finish, v)?;
    Ok(lay.finish())
}

/// Lays a seokdeung into `lay` on the frame's upright axis, its heights over local `floor`, its base `side` square
/// from local `bed` (the house's `seokdeung(m, c, zM, zBed)`); hangs the core's light. Returns the core's row.
pub(super) fn lay_seokdeung(
    lay: &mut Layer<'_>,
    side: f64,
    floor: f64,
    bed: f64,
    finish: &SeokdeungFinish,
    v: &PieceValues,
) -> Result<usize> {
    let s = &v.seokdeung;
    let stone = &finish.stone;
    let z_base = floor + s.base_top;
    let z_shaft = floor + s.shaft_top;
    square(lay, side, bed, z_base, stone, SOLID)?;
    square(lay, s.shaft, z_base, z_shaft, stone, SOLID)?;
    let z_deck = z_shaft + s.deck_t;
    square(lay, s.deck, z_shaft, z_deck, stone, SOLID)?;
    let z_box = z_deck + s.box_h;
    let (o, h) = ((s.core + s.post) * HALF, s.post * HALF);
    for sx in SIDES {
        for sy in SIDES {
            let (x, y) = (sx * o, sy * o);
            lay.add(
                Vec3::new(x - h, y - h, z_deck),
                Vec3::new(x + h, y + h, z_box),
                stone,
                SOLID,
            )?;
        }
    }
    let core = square(lay, s.core, z_deck, z_box, &finish.fire, PROP)?;
    hang(lay, &s.light, core);
    let z_eave = z_box + s.eave_t;
    square(lay, s.eave, z_box, z_eave, stone, SOLID)?;
    let z_roof = z_eave + s.roof_t;
    square(lay, s.roof, z_eave, z_roof, stone, SOLID)?;
    square(lay, s.finial, z_roof, z_roof + s.finial_h, stone, SOLID)?;
    Ok(core)
}
