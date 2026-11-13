//! The round side table (`Fitout.luau` `roundTable` as the house's HWA side table sets it: a disc base on sabots, a
//! turned pedestal with collars, a plain round top, and the rim when given). Its values are [`SideTableValues`], read
//! from Kit.

use std::f64::consts::TAU;

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::{Kit, KitError};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::game::RowFlags;
use crate::study::PieceTag;

/// Two: a radius's diameter, and a rim's set-backs from the top's two faces.
const TWO: f64 = 2.0;
/// The base's radius as a share of the top's (the house's HWA side tables: `init.luau`, the top's radius halved).
const BASE_OF_TOP: f64 = 0.5;
/// The pedestal's top radius as a share of its foot's (`Fitout.pedestal`'s turned post).
const POST_TAPER: f64 = 0.5;
/// The share of the base's thickness the rim band leaves above it and below it (`Furniture.discBase`: the band
/// rounds the middle half of the edge).
const RIM_SET: f64 = 0.25;
/// An upright Cyl's axes: its axis (`u`) up.
const UPRIGHT: [Vec3; 3] = [Vec3::Z, Vec3::X, Vec3::Y];

/// `Kit.Detail.COLLAR_H`.
const COLLAR_H: [&str; 2] = ["Detail", "COLLAR_H"];
/// `Kit.Plan.PEDESTAL_W`.
const PEDESTAL_W: [&str; 2] = ["Plan", "PEDESTAL_W"];
/// `Kit.Detail.STOOL_BASE_T`.
const STOOL_BASE_T: [&str; 2] = ["Detail", "STOOL_BASE_T"];
/// `Kit.Detail.BRASS_LINE_D`.
const BRASS_LINE_D: [&str; 2] = ["Detail", "BRASS_LINE_D"];
/// `Kit.Detail.SABOTS`.
const SABOTS: [&str; 2] = ["Detail", "SABOTS"];
/// `Kit.Detail.SABOT_SET`.
const SABOT_SET: [&str; 2] = ["Detail", "SABOT_SET"];
/// `Kit.Detail.SABOT_R`.
const SABOT_R: [&str; 2] = ["Detail", "SABOT_R"];
/// Every path the values read, for their fingerprint.
const PATHS: [[&str; 2]; 7] = [
    COLLAR_H,
    PEDESTAL_W,
    STOOL_BASE_T,
    BRASS_LINE_D,
    SABOTS,
    SABOT_SET,
    SABOT_R,
];

/// The side table's values (`Kit.Detail`, `Kit.Plan`), studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SideTableValues {
    /// `COLLAR_H`: a collar's height.
    pub collar_h: f64,
    /// `Kit.Plan.PEDESTAL_W`: the pedestal's width at its foot.
    pub pedestal_w: f64,
    /// `STOOL_BASE_T`: the disc base's thickness.
    pub base_t: f64,
    /// `BRASS_LINE_D`: a rim's reach past what it rounds, and its set-back from the top's faces.
    pub brass_line_d: f64,
    /// `SABOTS`: the sabots under the disc base.
    pub sabots: u32,
    /// `SABOT_SET`: a sabot's centre in from the base's edge.
    pub sabot_set: f64,
    /// `SABOT_R`: a sabot's radius.
    pub sabot_r: f64,
}

impl SideTableValues {
    /// Reads them from `kit`, adding their text's fingerprint to `print`.
    pub(super) fn read(
        kit: &Kit,
        print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), KitError> {
        let mut print = print;
        for path in &PATHS {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            collar_h: kit.number(&COLLAR_H)?,
            pedestal_w: kit.number(&PEDESTAL_W)?,
            base_t: kit.number(&STOOL_BASE_T)?,
            brass_line_d: kit.number(&BRASS_LINE_D)?,
            sabots: kit.number(&SABOTS)? as u32,
            sabot_set: kit.number(&SABOT_SET)?,
            sabot_r: kit.number(&SABOT_R)?,
        };
        Ok((values, print))
    }
}

/// The side table's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct SideTableFinish {
    /// The base, pedestal and top.
    pub frame: FinishKey,
    /// The sabots, the base's rim band and the collars (the house side table gives its collars and base trim one
    /// finish).
    pub trim: FinishKey,
    /// The rim round the top's edge, when the table has one.
    pub rim: Option<FinishKey>,
}

/// A round side table of top radius `radius` centred on the frame's origin, its top at [`PieceValues::table_z`] and
/// [`PieceValues::table_top_t`] thick:
/// - a disc base half the top's radius and [`SideTableValues::base_t`] thick (`Furniture.discBase`), raised
///   [`PieceValues::sabot_h`] on [`SideTableValues::sabots`] trim sabots [`SideTableValues::sabot_set`] in from its
///   edge (the first a half step round from local x), with a trim rim band [`SideTableValues::brass_line_d`] proud
///   round the middle half of its edge;
/// - a turned pedestal (`Furniture.turnedPost`) of [`PieceValues::post_segs`] sections narrowing from half
///   [`SideTableValues::pedestal_w`] at the base to half that under the top, with a trim collar
///   [`SideTableValues::collar_h`] high, [`PieceValues::collar_d`] proud, at its foot and its top;
/// - the round top, and with [`SideTableFinish::rim`] a rim [`SideTableValues::brass_line_d`] proud round its edge,
///   set that far in from its two faces.
///
/// Every part stays inside the top's circle (grown by the rim when there is one), from the floor to the top.
pub fn side_table(
    frame: &Frame,
    radius: f64,
    finish: &SideTableFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let s = &v.side_table;
    let mut lay = Layer::new(frame, source, v);
    let z_under = v.table_z - v.table_top_t;
    let z_base = base(&mut lay, radius * BASE_OF_TOP, finish, v)?;
    let foot = s.pedestal_w * HALF;
    let r_at = |z: f64| foot + (foot * POST_TAPER - foot) * (z - z_base) / (z_under - z_base);
    let seg = (z_under - z_base) / f64::from(v.post_segs);
    for i in 0..v.post_segs {
        let (za, zb) = (z_base + f64::from(i) * seg, z_base + f64::from(i + 1) * seg);
        disc(
            &mut lay,
            Vec3::ZERO,
            [za, zb],
            r_at((za + zb) * HALF),
            &finish.frame,
            SOLID,
        )?;
    }
    let ch = s.collar_h * HALF;
    for z in [z_base + ch, z_under - ch] {
        disc(
            &mut lay,
            Vec3::ZERO,
            [z - ch, z + ch],
            r_at(z) + v.collar_d,
            &finish.trim,
            DECOR,
        )?;
    }
    disc(&mut lay, Vec3::ZERO, [z_under, v.table_z], radius, &finish.frame, SOLID)?;
    if let Some(rim) = &finish.rim {
        let d = s.brass_line_d;
        disc(
            &mut lay,
            Vec3::ZERO,
            [z_under + d, v.table_z - d],
            radius + d,
            rim,
            DECOR,
        )?;
    }
    Ok(lay.finish())
}

/// The disc base of radius `r` on its sabots, with its rim band; returns its top.
fn base(lay: &mut Layer<'_>, r: f64, f: &SideTableFinish, v: &PieceValues) -> Result<f64> {
    let s = &v.side_table;
    let (z0, z1) = (v.sabot_h, v.sabot_h + s.base_t);
    disc(lay, Vec3::ZERO, [z0, z1], r, &f.frame, SOLID)?;
    let q = s.base_t * RIM_SET;
    disc(lay, Vec3::ZERO, [z0 + q, z1 - q], r + s.brass_line_d, &f.trim, DECOR)?;
    let d = r - s.sabot_set;
    for k in 0..s.sabots {
        let (sin, cos) = (TAU * (f64::from(k) + HALF) / f64::from(s.sabots)).sin_cos();
        disc(
            lay,
            Vec3::new(d * cos, d * sin, 0.0),
            [0.0, z0],
            s.sabot_r,
            &f.trim,
            SOLID,
        )?;
    }
    Ok(z1)
}

/// An upright Cyl of radius `r` about local `at` (its z unused) from `z0` to `z1` (`Kit.cylinder`).
fn disc(
    lay: &mut Layer<'_>,
    at: Vec3,
    [z0, z1]: [f64; 2],
    r: f64,
    finish: &FinishKey,
    flags: RowFlags,
) -> Result<usize> {
    let centre = Vec3::new(at.x, at.y, (z0 + z1) * HALF);
    lay.solid(Shape::Cyl, centre, UPRIGHT, [z1 - z0, TWO * r, TWO * r], finish, flags)
}
