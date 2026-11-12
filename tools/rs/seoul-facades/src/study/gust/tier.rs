//! One GUST tier (html lines 540 to 585): its oak eave and light line, then each face: a chamfer's stone masses round
//! a lit bitsal slot, or a main face's piers and brackets, its core panel or loggia, an occasional bay beside the core
//! and the bronze blades leaning one way, the next tier the other.

use super::blocks::Block;
use super::{EAVE_LIFT_LEN, HALVE, NO_TURN, at, face_box, turned_box};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::pieces::{bracket, diag_bars, eave_prof, loggia, vline};
use crate::study::poly::{D2R, Edge, EdgeTag, Poly};
use crate::study::ring::Profile;
use crate::study::rng::Lcg;

/// The eave's height over the tier's top (html line 541, `eh = 10`).
const EAVE_H: f64 = 10.0;
/// The blades' lean, in degrees (html line 542, `22 * D2R`, twice).
const BLADE_LEAN_DEG: f64 = 22.0;
/// The blades' yaw, in degrees, signed as the lean (html line 583, `sgn * 35 * D2R`).
const BLADE_YAW_DEG: f64 = 35.0;
/// The signs: the lean's on odd tiers (block plus tier) and the far range's side (html lines 541 and 574).
const POS: f64 = 1.0;
/// The lean's sign on even tiers and the near range's side (html lines 541 and 574).
const NEG: f64 = -1.0;
/// A half-width's two sides (html lines 551, `sw * 2`, and 561, `zh * 2`).
const SIDES: f64 = 2.0;

/// The tier eave's projection, corner lift and extra projection at a corner (html lines 543 and 544, `14`, `10` and
/// `8`): the light line follows the eave.
const EAVE_P: f64 = 14.0;
const EAVE_LIFT: f64 = 10.0;
const EAVE_EXTRA: f64 = 8.0;
/// The eave's reach inside the face past the recess (html line 543, `rec + 1`).
const EAVE_INN: f64 = 1.0;
/// The light line under the eave (html line 544): its depth inside and outside its edge, its height, its rise as a
/// share of the eave's height and its drop below that.
const LINE_IN: f64 = 2.0;
const LINE_OUT: f64 = 0.5;
const LINE_H: f64 = 2.2;
const LINE_RISE: f64 = 0.45;
const LINE_DROP: f64 = 2.4;

/// A chamfer's lit slot, a share of the chamfer each side of its middle (html line 547, `sw = f.L * 0.2`).
const SLOT_SHARE: f64 = 0.2;
/// The light lines' inset from a chamfer's ends and their depth (html lines 550 and 562).
const VLINE_INSET: f64 = 3.0;
const VLINE_D: f64 = 0.7;
/// A chamfer's hanji: its chance, its offset from the recess and its thickness (html line 551).
const SLOT_HANJI_P: f64 = 0.7;
const SLOT_HANJI_BACK: f64 = 0.8;
const SLOT_HANJI_T: f64 = 0.5;
/// A chamfer's bitsal: its margin from the masses, its margin from the tier's ends, its depth, bar width and bar
/// thickness (html line 552).
const SLOT_MARGIN: f64 = 1.0;
const SLOT_PAD: f64 = 2.0;
const SLOT_D: f64 = -3.0;
const SLOT_BW: f64 = 1.5;
const SLOT_BT: f64 = 3.0;

/// A main face this long is wide: a wider core, and loggias on the loggia blocks (html lines 555 and 560).
const WIDE_FACE: f64 = 300.0;
/// The core's half-width on a wide face and on a narrow one (html line 555).
const CORE_HALF_WIDE: f64 = 28.0;
const CORE_HALF: f64 = 15.0;
/// The gap between the core (or a bay) and the blades' range (html lines 556 and 577).
const RANGE_GAP: f64 = 3.0;
/// The end piers: their width, which also starts the blades' ranges, and their centre (html lines 556 to 559).
const PIER_W: f64 = 14.0;
const PIER_U: f64 = 7.0;
/// The piers' brackets' scale (html line 559).
const PIER_BRACKET_SCALE: f64 = 0.75;
/// The core panel's width past the core (html line 561, `zh * 2 + 6`).
const CORE_PANEL_EXTRA: f64 = 6.0;
/// The core loggia's jambs: their offset past the core and width (html lines 564 and 565).
const JAMB_OFF: f64 = 1.5;
const JAMB_W: f64 = 5.0;
/// A bay beside the core: the least range that may hold one, its chance, its width (least and spread), its chance of
/// being stone rather than a loggia, and its loggia's jamb offset and width (html lines 570 to 574).
const BAY_MIN_RANGE: f64 = 130.0;
const BAY_P: f64 = 0.38;
const BAY_W_MIN: f64 = 30.0;
const BAY_W_SPAN: f64 = 18.0;
const BAY_STONE_P: f64 = 0.5;
const BAY_JAMB_OFF: f64 = 1.5;
const BAY_JAMB_W: f64 = 3.0;
/// The blades' spacings, a factor of the block's, one drawn per range (html line 581).
const SPACING: [f64; 4] = [0.72, 1.0, 1.0, 1.5];
/// The blades' margin from their range's ends past the lean's reach, and their depth short of the recess (html lines
/// 582 and 583).
const BLADE_MARGIN: f64 = 2.0;
const BLADE_DEPTH_LESS: f64 = 3.0;

/// The tier's sites: the html line of each drawing call.
const SITE_EAVE: u32 = 543;
const SITE_EAVE_LINE: u32 = 544;
const SITE_SLOT_MASS_A: u32 = 548;
const SITE_SLOT_MASS_B: u32 = 549;
const SITE_SLOT_LINES: u32 = 550;
const SITE_SLOT_HANJI: u32 = 551;
const SITE_SLOT_BITSAL: u32 = 552;
const SITE_PIER_A: u32 = 557;
const SITE_PIER_B: u32 = 558;
const SITE_PIER_BRACKETS: u32 = 559;
const SITE_CORE_PANEL: u32 = 561;
const SITE_CORE_LINE: u32 = 562;
const SITE_CORE_JAMB_A: u32 = 564;
const SITE_CORE_JAMB_B: u32 = 565;
const SITE_CORE_LOGGIA: u32 = 566;
const SITE_BAY_STONE: u32 = 572;
const SITE_BAY_JAMB: u32 = 574;
const SITE_BAY_LOGGIA: u32 = 575;
const SITE_BLADES: u32 = 583;

/// One tier's levels and blade lean (html lines 541 and 542).
#[derive(Clone, Copy, Debug)]
pub(super) struct Tier {
    /// The tier's foot (`ta`).
    ta: f64,
    /// The eave's foot (`tb - eh`).
    foot: f64,
    /// The face's height under the eave (`hb`).
    hb: f64,
    /// Its middle (`yc`).
    yc: f64,
    /// The lean's sign (`sgn`).
    sgn: f64,
    /// The lean (`lean`).
    lean: f64,
    /// Half the lean's reach along the face (`mh`).
    mh: f64,
    /// A blade's length (`hl`).
    hl: f64,
}

impl Tier {
    /// Tier `ti` of block `k`, from `tr`, its `[foot, top]` (html lines 541 and 542).
    pub(super) fn new(tr: [f64; 2], k: usize, ti: usize) -> Self {
        let [ta, tb] = tr;
        let hb = tb - EAVE_H - ta;
        let sgn = if (ti + k) % 2 == 1 { POS } else { NEG };
        let lean = sgn * BLADE_LEAN_DEG * D2R;
        Self {
            ta,
            foot: tb - EAVE_H,
            hb,
            yc: ta + hb / HALVE,
            sgn,
            lean,
            mh: hb * (BLADE_LEAN_DEG * D2R).tan() / HALVE,
            hl: hb / lean.cos(),
        }
    }
}

/// The tier's eave rings round `poly`, then each of its faces `fs` (html lines 543 to 585).
pub(super) fn build(t: &mut Tower, rng: &mut Lcg, b: &Block, poly: &Poly, fs: &[Edge], tier: &Tier) -> Result<()> {
    let eave = eave_prof(EAVE_P, EAVE_H, EAVE_LIFT, EAVE_EXTRA, b.rec + EAVE_INN);
    at(t, SITE_EAVE);
    t.ring(Mat::Oak, poly, tier.foot, &eave, EAVE_LIFT_LEN)?;
    let line: Profile = Box::new(|f| {
        let o = EAVE_P + EAVE_EXTRA * f;
        let y = EAVE_LIFT * f + EAVE_H * LINE_RISE - LINE_DROP;
        [
            [o - LINE_IN, y],
            [o + LINE_OUT, y],
            [o + LINE_OUT, y + LINE_H],
            [o - LINE_IN, y + LINE_H],
        ]
    });
    at(t, SITE_EAVE_LINE);
    t.ring(Mat::Line, poly, tier.foot, &line, EAVE_LIFT_LEN)?;
    for f in fs {
        if f.tag == EdgeTag::Chamfer {
            chamfer(t, rng, b, f, tier)?;
        } else {
            main_face(t, rng, b, f, tier)?;
        }
    }
    Ok(())
}

/// `fbox(T, mat, f, u, yc, -rec / 2, w, hb, rec)`: a panel `w` wide the face's height under the eave, filling the
/// recess (html lines 548 to 574).
fn panel(t: &mut Tower, mat: Mat, f: &Edge, u: f64, w: f64, tier: &Tier, rec: f64) -> Result<()> {
    face_box(t, mat, f, [u, tier.yc, -rec / HALVE], [w, tier.hb, rec])
}

/// A chamfer: two stone masses round a lit bitsal slot, light lines at its ends (html lines 547 to 552).
fn chamfer(t: &mut Tower, rng: &mut Lcg, b: &Block, f: &Edge, tier: &Tier) -> Result<()> {
    let rec = b.rec;
    let sw = f.l * SLOT_SHARE;
    let mw = f.l / HALVE - sw;
    at(t, SITE_SLOT_MASS_A);
    panel(t, Mat::Stone, f, mw / HALVE, mw, tier, rec)?;
    at(t, SITE_SLOT_MASS_B);
    panel(t, Mat::Stone, f, f.l - mw / HALVE, mw, tier, rec)?;
    at(t, SITE_SLOT_LINES);
    vline(t, f, VLINE_INSET, tier.ta, tier.foot, VLINE_D)?;
    vline(t, f, f.l - VLINE_INSET, tier.ta, tier.foot, VLINE_D)?;
    if rng.rnd() < SLOT_HANJI_P {
        at(t, SITE_SLOT_HANJI);
        let c = [f.l / HALVE, tier.yc, -rec + SLOT_HANJI_BACK];
        face_box(t, Mat::Hanji, f, c, [sw * SIDES, tier.hb, SLOT_HANJI_T])?;
    }
    at(t, SITE_SLOT_BITSAL);
    let (u0, u1) = (mw + SLOT_MARGIN, f.l - mw - SLOT_MARGIN);
    let (y0, y1) = (tier.ta + SLOT_PAD, tier.foot - SLOT_PAD);
    diag_bars(t, Mat::Bronze, f, u0, u1, y0, y1, b.ls, SLOT_D, SLOT_BW, SLOT_BT)?;
    Ok(())
}

/// A main face: end piers with brackets, the core panel or loggia, then the bays and blades (html lines 555 to 584).
fn main_face(t: &mut Tower, rng: &mut Lcg, b: &Block, f: &Edge, tier: &Tier) -> Result<()> {
    let rec = b.rec;
    let zh = if f.l > WIDE_FACE { CORE_HALF_WIDE } else { CORE_HALF };
    let (za, zb) = (f.l / HALVE - zh, f.l / HALVE + zh);
    let ranges = [[PIER_W, za - RANGE_GAP], [zb + RANGE_GAP, f.l - PIER_W]];
    at(t, SITE_PIER_A);
    panel(t, Mat::Stone, f, PIER_U, PIER_W, tier, rec)?;
    at(t, SITE_PIER_B);
    panel(t, Mat::Stone, f, f.l - PIER_U, PIER_W, tier, rec)?;
    at(t, SITE_PIER_BRACKETS);
    bracket(t, f, PIER_U, tier.foot, PIER_BRACKET_SCALE)?;
    bracket(t, f, f.l - PIER_U, tier.foot, PIER_BRACKET_SCALE)?;
    if !(b.log && f.l > WIDE_FACE) {
        at(t, SITE_CORE_PANEL);
        panel(t, Mat::Stone, f, f.l / HALVE, zh * SIDES + CORE_PANEL_EXTRA, tier, rec)?;
        at(t, SITE_CORE_LINE);
        vline(t, f, f.l / HALVE, tier.ta, tier.foot, VLINE_D)?;
    } else {
        at(t, SITE_CORE_JAMB_A);
        panel(t, Mat::SigBronze, f, za - JAMB_OFF, JAMB_W, tier, rec)?;
        at(t, SITE_CORE_JAMB_B);
        panel(t, Mat::SigBronze, f, zb + JAMB_OFF, JAMB_W, tier, rec)?;
        at(t, SITE_CORE_LOGGIA);
        loggia(t, rng, f, za, zb, tier.ta, tier.foot, rec)?;
    }
    let rs = bays(t, rng, b, f, tier, ranges)?;
    let (c, turn) = (
        [tier.yc, -rec / HALVE],
        [tier.sgn * BLADE_YAW_DEG * D2R, tier.lean, NO_TURN],
    );
    let s = [b.bw, tier.hl, rec - BLADE_DEPTH_LESS];
    for r in rs {
        let sp = b.sp * SPACING[(rng.rnd() * SPACING.len() as f64).floor() as usize];
        let mut u = r[0] + tier.mh + BLADE_MARGIN;
        while u <= r[1] - tier.mh - BLADE_MARGIN {
            at(t, SITE_BLADES);
            turned_box(t, Mat::Bronze, f, [u, c[0], c[1]], s, turn)?;
            u += sp;
        }
    }
    Ok(())
}

/// The blades' two ranges beside the core, each perhaps shortened by a blank or loggia bay at its core end (html
/// lines 568 to 579).
fn bays(
    t: &mut Tower,
    rng: &mut Lcg,
    b: &Block,
    f: &Edge,
    tier: &Tier,
    ranges: [[f64; 2]; 2],
) -> Result<Vec<[f64; 2]>> {
    let rec = b.rec;
    let mut rs = Vec::with_capacity(ranges.len());
    for (ri, r) in ranges.iter().enumerate() {
        if r[1] - r[0] > BAY_MIN_RANGE && rng.rnd() < BAY_P {
            let bwid = BAY_W_MIN + rng.rnd() * BAY_W_SPAN;
            let near = ri == 0;
            let c = if near { r[1] - bwid / HALVE } else { r[0] + bwid / HALVE };
            if rng.rnd() < BAY_STONE_P {
                at(t, SITE_BAY_STONE);
                panel(t, Mat::Stone, f, c, bwid, tier, rec)?;
            } else {
                let side = if near { NEG } else { POS };
                at(t, SITE_BAY_JAMB);
                panel(
                    t,
                    Mat::SigBronze,
                    f,
                    c + side * (bwid / HALVE + BAY_JAMB_OFF),
                    BAY_JAMB_W,
                    tier,
                    rec,
                )?;
                at(t, SITE_BAY_LOGGIA);
                loggia(t, rng, f, c - bwid / HALVE, c + bwid / HALVE, tier.ta, tier.foot, rec)?;
            }
            rs.push(if near {
                [r[0], r[1] - bwid - RANGE_GAP]
            } else {
                [r[0] + bwid + RANGE_GAP, r[1]]
            });
        } else {
            rs.push(*r);
        }
    }
    Ok(rs)
}
