//! The A7 low table (`Hall.luau` `waitingLounge`'s: `Fitout.luau` `loungeTable` with its inlaid top and slim legs).
//! Its values are [`LowTableValues`], read from Kit.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::{Kit, KitError};
use seoul_core::finishes::FinishKey;

use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::game::RowFlags;
use crate::study::PieceTag;

/// Two: the sides of a sabot round its leg's foot, and of a wedge's set-backs.
const TWO: f64 = 2.0;
/// The stretchers' height up the legs, as a share of the top's underside (`loungeTable`: a quarter of the way up).
const STRETCHER_RISE: f64 = 0.25;

/// `Kit.Detail.TABLE_BASE_INSET`.
const TABLE_BASE_INSET: [&str; 2] = ["Detail", "TABLE_BASE_INSET"];
/// `Kit.Detail.STOOL_LEG`.
const STOOL_LEG: [&str; 2] = ["Detail", "STOOL_LEG"];
/// `Kit.Detail.APRON_H`.
const APRON_H: [&str; 2] = ["Detail", "APRON_H"];
/// `Kit.Detail.STRETCHER`.
const STRETCHER: [&str; 2] = ["Detail", "STRETCHER"];
/// `Kit.Detail.TENON`.
const TENON: [&str; 2] = ["Detail", "TENON"];
/// `Kit.Detail.WEDGE_W`.
const WEDGE_W: [&str; 2] = ["Detail", "WEDGE_W"];
/// `Kit.Detail.INLAY_STEP`.
const INLAY_STEP: [&str; 2] = ["Detail", "INLAY_STEP"];
/// `Kit.Detail.TOP_EDGE_IN`.
const TOP_EDGE_IN: [&str; 2] = ["Detail", "TOP_EDGE_IN"];
/// `Kit.Detail.TOP_BORDER`.
const TOP_BORDER: [&str; 2] = ["Detail", "TOP_BORDER"];
/// `Kit.Detail.INLAY_W`.
const INLAY_W: [&str; 2] = ["Detail", "INLAY_W"];
/// Every path the values read, for their fingerprint.
const PATHS: [[&str; 2]; 10] = [
    TABLE_BASE_INSET,
    STOOL_LEG,
    APRON_H,
    STRETCHER,
    TENON,
    WEDGE_W,
    INLAY_STEP,
    TOP_EDGE_IN,
    TOP_BORDER,
    INLAY_W,
];

/// The low table's values (`Kit.Detail`), studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LowTableValues {
    /// `TABLE_BASE_INSET`: the legs' centres in from the top's edges.
    pub base_inset: f64,
    /// `STOOL_LEG`: a leg's section at its top (at its foot, [`PieceValues::stool_leg_foot`]).
    pub leg: f64,
    /// `APRON_H`: the apron's height under the top.
    pub apron_h: f64,
    /// `STRETCHER`: the apron's and stretchers' section.
    pub stretcher: f64,
    /// `TENON`: a through-tenon's reach out of its leg.
    pub tenon: f64,
    /// `WEDGE_W`: a tenon's wedge's section.
    pub wedge_w: f64,
    /// `INLAY_STEP`: each ring of the top's profile under the next one in.
    pub inlay_step: f64,
    /// `TOP_EDGE_IN`: the edge band in from the top's edge.
    pub top_edge_in: f64,
    /// `TOP_BORDER`: the border's width round the field.
    pub top_border: f64,
    /// `INLAY_W`: the inlay line's width.
    pub inlay_w: f64,
}

impl LowTableValues {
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
            base_inset: kit.number(&TABLE_BASE_INSET)?,
            leg: kit.number(&STOOL_LEG)?,
            apron_h: kit.number(&APRON_H)?,
            stretcher: kit.number(&STRETCHER)?,
            tenon: kit.number(&TENON)?,
            wedge_w: kit.number(&WEDGE_W)?,
            inlay_step: kit.number(&INLAY_STEP)?,
            top_edge_in: kit.number(&TOP_EDGE_IN)?,
            top_border: kit.number(&TOP_BORDER)?,
            inlay_w: kit.number(&INLAY_W)?,
        };
        Ok((values, print))
    }
}

/// The low table's finishes (the house waiting lounge's: an oak top with a brass inlay, oak legs on brass sabots,
/// walnut tenons).
#[derive(Clone, Debug, PartialEq)]
pub struct LowTableFinish {
    /// The top's field.
    pub field: FinishKey,
    /// The top's edge band and border.
    pub border: FinishKey,
    /// The top's inlay line.
    pub inlay: FinishKey,
    /// The legs, apron, stretchers and wedges.
    pub frame: FinishKey,
    /// The sabots.
    pub trim: FinishKey,
    /// The tenons.
    pub joinery: FinishKey,
}

/// A low table `length` along local x and `depth` along local y, centred on the frame's origin, its top at
/// [`PieceValues::table_z`] and [`PieceValues::table_top_t`] thick (`loungeTable` with its `top` and `legs`):
/// - four slim legs (`Fitout.taperedLegs`) with their centres [`LowTableValues::base_inset`] in from the top's
///   corners, each [`PieceValues::post_segs`] sections narrowing from [`LowTableValues::leg`] under the top to
///   [`PieceValues::stool_leg_foot`] at the foot, on trim sabots [`PieceValues::sabot_h`] high; an apron
///   [`LowTableValues::apron_h`] high round under the top, stretchers a quarter of the way up, and at the stretchers
///   along local x a tenon out of each leg's face with its wedge;
/// - the A7 top (`Fitout.tableTop`): its lower half an edge band [`LowTableValues::top_edge_in`] in from the edge; its
///   upper half the border, an inlay line [`LowTableValues::inlay_w`] wide [`LowTableValues::top_border`] in, and the
///   field inside it, each ring [`LowTableValues::inlay_step`] under the next one in.
///
/// Every part stays inside the top's rect, from the floor to the top.
pub fn low_table(
    frame: &Frame,
    length: f64,
    depth: f64,
    finish: &LowTableFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let t = &v.low_table;
    let mut lay = Layer::new(frame, source, v);
    let z_under = v.table_z - v.table_top_t;
    let (hx, hy) = (length * HALF - t.base_inset, depth * HALF - t.base_inset);
    let q = [-hx, -hy, hx, hy];
    legs(&mut lay, q, z_under, finish, v)?;
    top(&mut lay, [length, depth], [z_under, v.table_z], finish, v)?;
    Ok(lay.finish())
}

/// Adds the local box `size` about `centre`.
fn centred(lay: &mut Layer<'_>, centre: Vec3, size: Vec3, finish: &FinishKey, flags: RowFlags) -> Result<usize> {
    lay.add(centre - size * HALF, centre + size * HALF, finish, flags)
}

/// The legs on the corners of `q` (`[x0, y0, x1, y1]`) up to `z1`, their sabots, the apron, the stretchers and the
/// joinery (`taperedLegs` with its apron, stretchers and joinery).
fn legs(lay: &mut Layer<'_>, q: [f64; 4], z1: f64, f: &LowTableFinish, v: &PieceValues) -> Result<()> {
    let t = &v.low_table;
    let [x0, y0, x1, y1] = q;
    let z0 = v.sabot_h;
    let n = v.post_segs;
    let foot = v.stool_leg_foot;
    let side = |z: f64| foot + (t.leg - foot) * (z - z0) / (z1 - z0);
    let seg = (z1 - z0) / f64::from(n);
    for x in [x0, x1] {
        for y in [y0, y1] {
            for i in 0..n {
                let (za, zb) = (z0 + f64::from(i) * seg, z0 + f64::from(i + 1) * seg);
                let w = side((za + zb) * HALF);
                centred(
                    lay,
                    Vec3::new(x, y, (za + zb) * HALF),
                    Vec3::new(w, w, seg),
                    &f.frame,
                    SOLID,
                )?;
            }
            let s = foot + TWO * v.collar_d;
            centred(lay, Vec3::new(x, y, z0 * HALF), Vec3::new(s, s, z0), &f.trim, SOLID)?;
        }
    }
    let st = t.stretcher;
    ring(lay, q, [z1 - t.apron_h, z1], st, &f.frame)?;
    let zs = z1 * STRETCHER_RISE;
    ring(lay, q, [zs - st * HALF, zs + st * HALF], st, &f.frame)?;
    let o = side(zs) * HALF;
    for y in [y0, y1] {
        for (e, out) in [(x0, -1.0), (x1, 1.0)] {
            let tenon = Vec3::new(e + out * (o + t.tenon * HALF), y, zs);
            centred(lay, tenon, Vec3::new(t.tenon, st, st), &f.joinery, DECOR)?;
            let wedge = Vec3::new(e + out * (o + t.tenon), y, zs);
            let size = Vec3::new(t.wedge_w, t.wedge_w, st - TWO * v.coplanar_set);
            centred(lay, wedge, size, &f.frame, DECOR)?;
        }
    }
    Ok(())
}

/// A ring of four rails `w` square round the leg centres `q`, from `za` to `zb`: two along local x the full length
/// and two along local y between them.
fn ring(lay: &mut Layer<'_>, q: [f64; 4], [za, zb]: [f64; 2], w: f64, finish: &FinishKey) -> Result<()> {
    let [x0, y0, x1, y1] = q;
    let h = w * HALF;
    for y in [y0, y1] {
        lay.add(Vec3::new(x0, y - h, za), Vec3::new(x1, y + h, zb), finish, SOLID)?;
    }
    for x in [x0, x1] {
        lay.add(
            Vec3::new(x - h, y0 + h, za),
            Vec3::new(x + h, y1 - h, zb),
            finish,
            SOLID,
        )?;
    }
    Ok(())
}

/// The A7 top `[length, depth]` from `zu` to `z_top` (`Fitout.tableTop`'s rectangle): edge band, border, inlay, field.
fn top(
    lay: &mut Layer<'_>,
    [length, depth]: [f64; 2],
    [zu, z_top]: [f64; 2],
    f: &LowTableFinish,
    v: &PieceValues,
) -> Result<()> {
    let t = &v.low_table;
    let zm = (zu + z_top) * HALF;
    let st = t.inlay_step;
    let mut piece = |inset: f64, z0: f64, z1: f64, finish: &FinishKey, flags: RowFlags| {
        let (hx, hy) = (length * HALF - inset, depth * HALF - inset);
        lay.add(Vec3::new(-hx, -hy, z0), Vec3::new(hx, hy, z1), finish, flags)
    };
    piece(t.top_edge_in, zu, zm, &f.border, SOLID)?;
    piece(0.0, zm, z_top - TWO * st, &f.border, SOLID)?;
    piece(t.top_border, zm, z_top - st, &f.inlay, DECOR)?;
    piece(t.top_border + t.inlay_w, zm, z_top, &f.field, SOLID)?;
    Ok(())
}
