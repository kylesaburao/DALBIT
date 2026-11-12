//! A SKY GATE face other than the opening's (html lines 1090 to 1124): a corner mass or leg end with its light line, or
//! a framed face: the light lines between bays, the deep frames bay by tier (some double-height) with their oak sills
//! and their infill (a tteulsal screen, maybe with hanji, or mullions, maybe a loggia, or a blank), the plant louvres,
//! and under a band its brackets and, on the lower block, the planter on its top.

use super::segment::SegCtx;
use super::{HALVE, at, face_box};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::jsmath::js_round;
use crate::study::pieces::{bracket, grid_bars, loggia, louvres, vline};
use crate::study::poly::{Edge, EdgeTag};
use crate::study::rng::Lcg;

/// A leg's faces shorter than this are leg ends, solid like the corners (html line 1090, `f.L < 70`).
const LEG_END_MAX: f64 = 70.0;
/// The light lines' depth out on a corner mass and between bays (html lines 1092 and 1096).
const MASS_LINE_D: f64 = 0.7;
const BAY_LINE_D: f64 = -3.0;
/// The bays' target width, and the least bay count (html line 1095, `Math.max(1, Math.round(f.L / 112))`).
const BAY_W: f64 = 112.0;
const MIN_BAYS: f64 = 1.0;
/// The gap round each frame (html line 1095).
const GAP: f64 = 2.5;
/// A frame doubles with the tier above when the two meet within this (html line 1100, `< 0.01`), at this chance.
const MEET_TOL: f64 = 0.01;
const DOUBLE_CHANCE: f64 = 0.17;
/// The oak sill's height over the frame's foot member (html lines 1107 and 1108, `iy0 = y0 + m + 13`, `y0 + m + 6.5`).
const SILL_H: f64 = 13.0;
/// The sill's, a blank's and the mullions' depth as a share of the recess (html lines 1108, 1113 and 1114, `rec * 0.6`).
const INFILL_SHARE: f64 = 0.6;
/// The infill's checkerboard (`% 2 === 0`, faces paired by `fi >> 1`) and the chance it flips (html line 1109).
const CHECKER: usize = 2;
const FACE_PAIR_SHIFT: usize = 1;
const FLIP_CHANCE: f64 = 0.27;
/// The screen's hanji: its chance, set-in from the recess's back and thickness (html line 1110).
const HANJI_CHANCE: f64 = 0.5;
const HANJI_BACK: f64 = 0.8;
const HANJI_T: f64 = 0.5;
/// The tteulsal's depth share of the recess, bar width and thickness (html line 1111, `-rec * 0.4, 1.8, 3`).
const GRID_DEPTH_SHARE: f64 = 0.4;
const GRID_BW: f64 = 1.8;
const GRID_BT: f64 = 3.0;
/// The mullions: three at quarters, their depth out as a share of the recess, and their width (html line 1114, `q < 4`,
/// `-rec * 0.7, 1.2`).
const QUARTERS: u32 = 4;
const MULLION_DEPTH_SHARE: f64 = 0.7;
const MULLION_W: f64 = 1.2;
/// The first segment whose mullions are the signature metal (html line 1114, `si >= 2`: the legs).
const FIRST_LEG: usize = 2;
/// The widest opening a loggia fills whole; wider ones take its middle half (html lines 1115 and 1116, `W > 60`).
const LOGGIA_WHOLE_MAX: f64 = 60.0;
/// The middle half's ends, in quarters (html line 1115, `iu0 + W / 4`, `iu0 + 3 * W / 4`).
const LOGGIA_FROM: f64 = 1.0;
const LOGGIA_TO: f64 = 3.0;
/// The band's brackets keep this far in from the face's ends, at this scale (html line 1122).
const BRACKET_END: f64 = 6.0;
const BRACKET_SCALE: f64 = 1.0;
/// The louvres run the whole face, from its start (html line 1120, `0, f.L`).
const FACE_START: f64 = 0.0;
/// The lower block's planter on its top: its rise, depth out, share of the face, height and depth (html line 1123,
/// `top + 2.5, 9, f.L * 0.8, 3, 5`).
const PLANTER_Y: f64 = 2.5;
const PLANTER_D: f64 = 9.0;
const PLANTER_SHARE: f64 = 0.8;
const PLANTER_H: f64 = 3.0;
const PLANTER_T: f64 = 5.0;
/// The segment with the planter (html line 1123, `si === 0`).
const PLANTER_SEG: usize = 0;

/// The html lines of the faces' drawing calls.
const SITE_MASS: u32 = 1091;
const SITE_MASS_LINE: u32 = 1092;
const SITE_BAY_LINE: u32 = 1096;
const SITE_JAMB_A: u32 = 1103;
const SITE_JAMB_B: u32 = 1104;
const SITE_HEAD_A: u32 = 1105;
const SITE_HEAD_B: u32 = 1106;
const SITE_SILL: u32 = 1108;
const SITE_HANJI: u32 = 1110;
const SITE_GRID: u32 = 1111;
const SITE_BLANK: u32 = 1113;
const SITE_MULLION: u32 = 1114;
const SITE_LOGGIA_HALF: u32 = 1115;
const SITE_LOGGIA_WHOLE: u32 = 1116;
const SITE_LOUVRES: u32 = 1120;
const SITE_BRACKET: u32 = 1122;
const SITE_PLANTER: u32 = 1123;

/// Face `fi`, `f`, of the segment in `ctx` (html lines 1090 to 1124), any face but the opening's.
pub(super) fn face(t: &mut Tower, rng: &mut Lcg, ctx: &SegCtx<'_>, fi: usize, f: &Edge) -> Result<()> {
    let s = ctx.spec;
    let (rec, top) = (s.rec, s.y1);
    if f.tag == EdgeTag::Chamfer || (s.ty.is_some() && f.l < LEG_END_MAX) {
        face_box(
            t,
            SITE_MASS,
            Mat::Stone,
            f,
            [f.l / HALVE, (s.y0 + top) / HALVE, -rec / HALVE],
            [f.l, top - s.y0, rec],
        )?;
        at(t, SITE_MASS_LINE);
        return vline(t, f, f.l / HALVE, s.y0, ctx.levels.band_y, MASS_LINE_D);
    }
    let n = MIN_BAYS.max(js_round(f.l / BAY_W));
    let cw = f.l / n;
    // `n` is a whole count of at least one.
    let bays = n as usize;
    for li in 1..bays {
        at(t, SITE_BAY_LINE);
        vline(t, f, li as f64 * cw, s.y0, ctx.levels.plant_y, BAY_LINE_D)?;
    }
    for ci in 0..bays {
        bay_column(t, rng, ctx, fi, f, ci, cw)?;
    }
    for p in &ctx.levels.st.plants {
        at(t, SITE_LOUVRES);
        louvres(t, f, p[0], p[1], rec, FACE_START, f.l)?;
    }
    if s.band && f.tag == EdgeTag::Main {
        for j in 0..=bays {
            at(t, SITE_BRACKET);
            let u = (f.l - BRACKET_END).min(BRACKET_END.max(j as f64 * cw));
            bracket(t, f, u, ctx.levels.band_y, BRACKET_SCALE)?;
        }
        if ctx.si == PLANTER_SEG {
            face_box(
                t,
                SITE_PLANTER,
                Mat::Green,
                f,
                [f.l / HALVE, top + PLANTER_Y, PLANTER_D],
                [f.l * PLANTER_SHARE, PLANTER_H, PLANTER_T],
            )?;
        }
    }
    Ok(())
}

/// Bay `ci` (of width `cw`) of face `fi`, `f`: its frames up the tiers (html lines 1098 to 1118).
fn bay_column(t: &mut Tower, rng: &mut Lcg, ctx: &SegCtx<'_>, fi: usize, f: &Edge, ci: usize, cw: f64) -> Result<()> {
    let (s, tiers) = (ctx.spec, &ctx.levels.st.tiers);
    let (m, rec) = (s.m, s.rec);
    let mut ti = 0;
    while ti < tiers.len() {
        let tr = tiers[ti];
        let (mut t_end, t0, mut dbl) = (tr[1], ti, false);
        if ti + 1 < tiers.len() && (tiers[ti + 1][0] - tr[1]).abs() < MEET_TOL && rng.rnd() < DOUBLE_CHANCE {
            t_end = tiers[ti + 1][1];
            ti += 1;
            dbl = true;
        }
        let (y0, y1) = (tr[0] + GAP, t_end - GAP);
        let yc = (y0 + y1) / HALVE;
        let (u0, u1) = (ci as f64 * cw + GAP, (ci + 1) as f64 * cw - GAP);
        let um = (u0 + u1) / HALVE;
        let (d, fm) = (-rec / HALVE, s.fm);
        face_box(t, SITE_JAMB_A, fm, f, [u0 + m / HALVE, yc, d], [m, y1 - y0, rec])?;
        face_box(t, SITE_JAMB_B, fm, f, [u1 - m / HALVE, yc, d], [m, y1 - y0, rec])?;
        face_box(t, SITE_HEAD_A, fm, f, [um, y0 + m / HALVE, d], [u1 - u0, m, rec])?;
        face_box(t, SITE_HEAD_B, fm, f, [um, y1 - m / HALVE, d], [u1 - u0, m, rec])?;
        let (iu0, iu1, iy0, iy1) = (u0 + m, u1 - m, y0 + m + SILL_H, y1 - m);
        let w = iu1 - iu0;
        face_box(
            t,
            SITE_SILL,
            Mat::Oak,
            f,
            [um, y0 + m + SILL_H / HALVE, -rec * INFILL_SHARE],
            [w, SILL_H, rec * INFILL_SHARE],
        )?;
        let iyc = (iy0 + iy1) / HALVE;
        let checker = (ci + t0 + (fi >> FACE_PAIR_SHIFT)).is_multiple_of(CHECKER);
        if checker != (rng.rnd() < FLIP_CHANCE) {
            if rng.rnd() < HANJI_CHANCE {
                face_box(
                    t,
                    SITE_HANJI,
                    Mat::Hanji,
                    f,
                    [um, iyc, -rec + HANJI_BACK],
                    [w, iy1 - iy0, HANJI_T],
                )?;
            }
            at(t, SITE_GRID);
            grid_bars(
                t,
                Mat::Bronze,
                f,
                iu0,
                iu1,
                iy0,
                iy1,
                s.cell,
                -rec * GRID_DEPTH_SHARE,
                GRID_BW,
                GRID_BT,
            )?;
        } else {
            if !dbl && rng.rnd() < s.blank {
                face_box(
                    t,
                    SITE_BLANK,
                    Mat::Stone,
                    f,
                    [um, iyc, -rec * INFILL_SHARE],
                    [w, iy1 - iy0, rec * INFILL_SHARE],
                )?;
                ti += 1;
                continue;
            }
            let mullion = if ctx.si >= FIRST_LEG {
                Mat::SigBronze
            } else {
                Mat::Bronze
            };
            for q in 1..QUARTERS {
                face_box(
                    t,
                    SITE_MULLION,
                    mullion,
                    f,
                    [
                        iu0 + w * f64::from(q) / f64::from(QUARTERS),
                        iyc,
                        -rec * MULLION_DEPTH_SHARE,
                    ],
                    [MULLION_W, iy1 - iy0, rec * INFILL_SHARE],
                )?;
            }
            let quarters = f64::from(QUARTERS);
            if f.tag == EdgeTag::Main && w > LOGGIA_WHOLE_MAX && rng.rnd() < s.log {
                at(t, SITE_LOGGIA_HALF);
                let (la, lb) = (iu0 + w / quarters * LOGGIA_FROM, iu0 + LOGGIA_TO * w / quarters);
                loggia(t, rng, f, la, lb, iy0, iy1, rec)?;
            } else if f.tag == EdgeTag::Main && w <= LOGGIA_WHOLE_MAX && rng.rnd() < s.log {
                at(t, SITE_LOGGIA_WHOLE);
                loggia(t, rng, f, iu0, iu1, iy0, iy1, rec)?;
            }
        }
        ti += 1;
    }
    Ok(())
}
