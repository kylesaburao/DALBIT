//! SKY GATE after its park and ceiling (html lines 1130 to 1151): the lintel, the stone crown over the opening, glazed
//! underneath, the opening picked out in light, its band and soffit, the lit tteulsal screens and brackets on its main
//! faces; then the base collar on A and the seal on the east leg's face that looks most toward +z.

use super::segment::{BAND_EXTRA, BAND_LEN, BAND_LIFT, BAND_P, BAND_T};
use super::segs::{COLLAR_SEG, Outlines, SEAL_SEG, SEGS};
use super::{HALVE, at, face_box};
use crate::Result;
use crate::names::{Mat, StudyTower};
use crate::study::Tower;
use crate::study::pieces::{band, bracket, collar, collar_seat, grid_bars, seal};
use crate::study::poly::{Edge, EdgeTag, edges};
use crate::study::prism::PrismOpt;
use crate::study::rng::Lcg;
use crate::study::site::{SiteData, StadiumBay};

/// The lintel's foot and top (html line 1132, `2560, 2637`).
const LINTEL_Y0: f64 = 2560.0;
const LINTEL_Y1: f64 = 2637.0;
/// The glass under it: centre height, width and depth (html line 1133, `0, 2558.5, 0, 325, 3, 371`), on the axis.
const UNDER_Y: f64 = 2558.5;
const UNDER_W: f64 = 325.0;
const UNDER_H: f64 = 3.0;
const UNDER_D: f64 = 371.0;
/// The plan's axis (html lines 1133 and 1135, `x = 0`, `z = 0`).
const AXIS: f64 = 0.0;
/// The opening's light lines: on its two faces (html line 1134, `[-188.2, 188.2]`), the jambs' x, centre height and
/// height (line 1135, `±161.5, 2130, ..., 860`), the head's centre height and length (`2561`, `326`), and the lines'
/// width and thickness (`3`, `1.4`).
const LINE_ZS: [f64; 2] = [-188.2, 188.2];
const JAMB_X: f64 = 161.5;
const JAMB_Y: f64 = 2130.0;
const JAMB_H: f64 = 860.0;
const HEAD_Y: f64 = 2561.0;
const HEAD_L: f64 = 326.0;
const LINE_W: f64 = 3.0;
const LINE_T: f64 = 1.4;
/// The lintel band's reach in behind the face (html line 1137, `band(..., 2)`).
const BAND_INN: f64 = 2.0;
/// The soffit over the band (html line 1138, `2666, 2668`).
const SOFFIT_Y0: f64 = 2666.0;
const SOFFIT_Y1: f64 = 2668.0;
/// A main face longer than this takes three screens, else two (html line 1141, `f.L > 300 ? 3 : 2`).
const LONG_FACE: f64 = 300.0;
const LONG_SCREENS: u32 = 3;
const SHORT_SCREENS: u32 = 2;
/// A screen's width short of its share of the face (html line 1141, `f.L / n - 34`).
const SCREEN_SHORT: f64 = 34.0;
/// A screen's middle, half a share in (html line 1143, `j + 0.5`).
const MID_SHARE: f64 = 0.5;
/// The screen's hanji: centre height, depth out, height and thickness (html line 1144, `2594, 0.5, w, 48, 0.6`).
const HANJI_Y: f64 = 2594.0;
const HANJI_D: f64 = 0.5;
const HANJI_H: f64 = 48.0;
const HANJI_T: f64 = 0.6;
/// The screen's tteulsal: foot, top, cell, depth out, bar width and thickness (html line 1145, `2570, 2618, 12, 2.2,
/// 1.4, 2.4`).
const GRID_Y0: f64 = 2570.0;
const GRID_Y1: f64 = 2618.0;
const GRID_CELL: f64 = 12.0;
const GRID_D: f64 = 2.2;
const GRID_BW: f64 = 1.4;
const GRID_BT: f64 = 2.4;
/// The brackets keep this far in from the face's ends, at this scale (html line 1147).
const BRACKET_END: f64 = 6.0;
const BRACKET_SCALE: f64 = 1.0;
/// The seal: its height, depth out and size (html line 1151, `2400, 2, 44`), at the middle of its face.
const SEAL_Y: f64 = 2400.0;
const SEAL_D: f64 = 2.0;
const SEAL_S: f64 = 44.0;

/// The html lines of the drawing calls.
const SITE_LINTEL: u32 = 1132;
const SITE_UNDER: u32 = 1133;
const SITE_LINES: u32 = 1135;
const SITE_BAND: u32 = 1137;
const SITE_SOFFIT: u32 = 1138;
const SITE_HANJI: u32 = 1144;
const SITE_GRID: u32 = 1145;
const SITE_BRACKET: u32 = 1147;
const SITE_COLLAR: u32 = 1149;
const SITE_SEAL: u32 = 1151;
const SITE_SEAT: u32 = 1152;

/// Html lines 1130 to 1151, drawing from `rng` (the collar's glass), the collar on SKY GATE's site from `data`; returns
/// the collar's bay.
pub(super) fn build(t: &mut Tower, rng: &mut Lcg, data: &SiteData) -> Result<StadiumBay> {
    let outlines = Outlines::new();
    let bp = &outlines.bp;
    at(t, SITE_LINTEL);
    t.prism(rng, Mat::Stone, bp, bp, LINTEL_Y0, LINTEL_Y1, PrismOpt::default())?;
    at(t, SITE_UNDER);
    t.box_w(Mat::GlassBox, AXIS, UNDER_Y, AXIS, UNDER_W, UNDER_H, UNDER_D)?;
    for zz in LINE_ZS {
        at(t, SITE_LINES);
        t.box_w(Mat::Line, -JAMB_X, JAMB_Y, zz, LINE_W, JAMB_H, LINE_T)?;
        t.box_w(Mat::Line, JAMB_X, JAMB_Y, zz, LINE_W, JAMB_H, LINE_T)?;
        t.box_w(Mat::Line, AXIS, HEAD_Y, zz, HEAD_L, LINE_W, LINE_T)?;
    }
    at(t, SITE_BAND);
    band(
        t, bp, LINTEL_Y1, BAND_P, BAND_T, BAND_LIFT, BAND_EXTRA, BAND_LEN, BAND_INN,
    )?;
    at(t, SITE_SOFFIT);
    t.prism(rng, Mat::Soffit, bp, bp, SOFFIT_Y0, SOFFIT_Y1, PrismOpt::default())?;
    for f in edges(bp).iter().filter(|f| f.tag == EdgeTag::Main) {
        screens(t, f)?;
    }
    at(t, SITE_COLLAR);
    let bay = collar(t, rng, data, &outlines.a, StudyTower::Gate, SEGS[COLLAR_SEG].rec)?;
    if let Some(lf) = seal_face(&edges(&outlines.segs[SEAL_SEG])) {
        at(t, SITE_SEAL);
        seal(t, lf, lf.l / HALVE, SEAL_Y, SEAL_D, SEAL_S)?;
    }
    at(t, SITE_SEAT);
    let rec = SEGS[COLLAR_SEG].rec;
    t.collar_seat = Some(collar_seat(t, rng, data, &outlines.a, StudyTower::Gate, rec, &bay)?);
    Ok(bay)
}

/// The lintel's main face `f` (html lines 1141 to 1147): its lit screens, then its brackets.
fn screens(t: &mut Tower, f: &Edge) -> Result<()> {
    let count = if f.l > LONG_FACE { LONG_SCREENS } else { SHORT_SCREENS };
    let n = f64::from(count);
    let w = f.l / n - SCREEN_SHORT;
    for j in 0..count {
        let um = f.l * (f64::from(j) + MID_SHARE) / n;
        face_box(
            t,
            SITE_HANJI,
            Mat::Hanji,
            f,
            [um, HANJI_Y, HANJI_D],
            [w, HANJI_H, HANJI_T],
        )?;
        at(t, SITE_GRID);
        grid_bars(
            t,
            Mat::SigBronze,
            f,
            um - w / HALVE,
            um + w / HALVE,
            GRID_Y0,
            GRID_Y1,
            GRID_CELL,
            GRID_D,
            GRID_BW,
            GRID_BT,
        )?;
    }
    for j in 0..=count {
        at(t, SITE_BRACKET);
        let u = (f.l - BRACKET_END).min(BRACKET_END.max(f.l * f64::from(j) / n));
        bracket(t, f, u, LINTEL_Y1, BRACKET_SCALE)?;
    }
    Ok(())
}

/// The seal's face (html line 1150): of `fs`' main faces, sorted by their normal's z falling (a stable sort), the
/// first; that is the first main face, in edge order, whose normal's z is greatest. `None` when there is no main face.
fn seal_face(fs: &[Edge]) -> Option<&Edge> {
    fs.iter()
        .filter(|f| f.tag == EdgeTag::Main)
        .fold(None, |best: Option<&Edge>, f| match best {
            Some(b) if f.n[1] <= b.n[1] => Some(b),
            _ => Some(f),
        })
}
