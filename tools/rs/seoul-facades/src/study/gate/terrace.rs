//! An opening's inner face (html lines 1042 to 1089): all glass behind bronze mullions, with sky terraces 100 out,
//! staggered leg to leg: slab, brackets, deck, nose, balustrades, planters and their trees, tables and stools under
//! umbrellas on every other terrace, benches, a pergola on the rest, and each terrace's lift stop
//! ([`super::lift_stop`]).

use super::furniture::{TABLES, TURNS, pergola, table};
use super::segs::Seg;
use super::{HALVE, at, face_box, lift_stop};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::poly::{Edge, fpt};
use crate::study::rng::Lcg;

/// The mullions: the first one's place along the face, their spacing, their depth out, width and thickness (html line
/// 1043, `for (u = 13; u < f.L; u += 27) fbox(T, 'bronze', f, u, ..., -0.4, 1, ..., 2.2)`).
const MULLION_FIRST: f64 = 13.0;
const MULLION_STEP: f64 = 27.0;
const MULLION_D: f64 = -0.4;
const MULLION_W: f64 = 1.0;
const MULLION_T: f64 = 2.2;
/// The terraces stop this far below the top, and stand this far apart (html line 1044, `ty < top - 90; ty += 215`).
const TERRACE_TOP_CLEAR: f64 = 90.0;
const TERRACE_STEP: f64 = 215.0;
/// A terrace's width short of the face, and its depth out (html line 1045, `W = f.L - 110, P = 100`).
pub(super) const TERRACE_SHORT: f64 = 110.0;
const P: f64 = 100.0;
/// The slab's thickness (html line 1046).
const SLAB_H: f64 = 4.0;
/// The slab's four brackets: their spread over the width, the brackets' drop, set-in, width, height and depth short of
/// the slab (html line 1047, `um + W * (q / 3 - 0.5) * 0.9, ty - 5, P / 2 - 2, 5, 6, P - 4`).
const SLAB_BRACKETS: u32 = 4;
const SLAB_BRACKET_SPANS: f64 = 3.0;
pub(super) const CENTRED: f64 = 0.5;
const SLAB_BRACKET_SPREAD: f64 = 0.9;
const SLAB_BRACKET_DROP: f64 = 5.0;
const SLAB_BRACKET_IN: f64 = 2.0;
const SLAB_BRACKET_W: f64 = 5.0;
const SLAB_BRACKET_H: f64 = 6.0;
/// The deck's and the bracket's depth and width short of the slab (html lines 1047 and 1048, `W - 4`, `P - 4`).
const DECK_SHORT: f64 = 4.0;
/// The deck's rise and thickness (html line 1048).
const DECK_RISE: f64 = 2.3;
const DECK_H: f64 = 0.6;
/// The nose's light line: its drop, its reach past the slab, height and thickness (html line 1049).
const NOSE_DROP: f64 = 1.0;
const NOSE_OUT: f64 = 0.5;
const NOSE_H: f64 = 1.2;
const NOSE_T: f64 = 1.0;
/// The balustrades: the glass's centre and height over the deck, its set-in from the edges and its thickness, the
/// rail's height and its section (html lines 1050 and 1052).
const GUARD_Y: f64 = 5.0;
const GUARD_H: f64 = 5.6;
const GUARD_IN: f64 = 0.6;
const GUARD_T: f64 = 0.5;
const RAIL_Y: f64 = 8.0;
const RAIL_H: f64 = 0.7;
const RAIL_T: f64 = 1.0;
/// The two sides of a terrace (html line 1051, `[-1, 1]`).
pub(super) const SIDES: [f64; 2] = [-1.0, 1.0];
/// The front planters: their set-in from the sides and back from the edge, rise, width, height and depth (html line
/// 1053, `um + sd * (W / 2 - 14), ty + 4.2, P - 12, 20, 3.4, 16`).
const PLANTER_IN: f64 = 14.0;
const PLANTER_BACK: f64 = 12.0;
const PLANTER_Y: f64 = 4.2;
const PLANTER_W: f64 = 20.0;
const PLANTER_H: f64 = 3.4;
const PLANTER_D: f64 = 16.0;
/// The planter's tree: its foot and its radius, least and spread (html line 1054, `ty + 5.5`, `5 + rnd() * 2`).
const PLANTER_TREE_Y: f64 = 5.5;
const PLANTER_TREE_R: f64 = 5.0;
const TREE_R_SPREAD: f64 = 2.0;
/// The back tree: its set-in from the sides, its depth out, foot and least radius (html line 1055, `um + sd * (W / 2 -
/// 8), 14`, `ty + 2.6`, `4 + rnd() * 2`).
const BACK_TREE_IN: f64 = 8.0;
const BACK_TREE_D: f64 = 14.0;
const BACK_TREE_Y: f64 = 2.6;
const BACK_TREE_R: f64 = 4.0;
/// The middle planter and its green: back from the edge, the share of the width, rises, heights, depths and the
/// green's width short of the planter (html line 1057).
const BED_BACK: f64 = 6.0;
const BED_SHARE: f64 = 0.3;
const BED_Y: f64 = 4.0;
const BED_H: f64 = 3.0;
const BED_D: f64 = 6.0;
const BED_GREEN_Y: f64 = 6.6;
const BED_GREEN_SHORT: f64 = 2.0;
const BED_GREEN_H: f64 = 2.4;
const BED_GREEN_D: f64 = 4.0;
/// The benches at the back: three, a share of the width apart, their rise, depth out, width, height and depth (html
/// line 1068, `um + q * W * 0.3, ty + 4, 5, 18, 1, 4`).
const BENCH_REACH: i32 = 1;
const BENCH_SHARE: f64 = 0.3;
const BENCH_Y: f64 = 4.0;
const BENCH_D: f64 = 5.0;
const BENCH_W: f64 = 18.0;
const BENCH_H: f64 = 1.0;
const BENCH_T: f64 = 4.0;

/// The html lines of the inner face's drawing calls.
const SITE_MULLION: u32 = 1043;
const SITE_SLAB: u32 = 1046;
const SITE_SLAB_BRACKET: u32 = 1047;
const SITE_DECK: u32 = 1048;
const SITE_NOSE: u32 = 1049;
const SITE_FRONT_GUARD: u32 = 1050;
const SITE_SIDE_GUARD: u32 = 1052;
const SITE_PLANTER: u32 = 1053;
const SITE_PLANTER_TREE: u32 = 1054;
const SITE_BACK_TREE: u32 = 1055;
const SITE_BED: u32 = 1057;
const SITE_BENCH: u32 = 1068;

/// The inner face `f` of segment `s` (html lines 1043 to 1087): the mullions, then the terraces from `s.ty` up.
pub(super) fn inner_face(t: &mut Tower, rng: &mut Lcg, s: &Seg, f: &Edge) -> Result<()> {
    let top = s.y1;
    let mut u = MULLION_FIRST;
    while u < f.l {
        face_box(
            t,
            SITE_MULLION,
            Mat::Bronze,
            f,
            [u, (s.y0 + top) / HALVE, MULLION_D],
            [MULLION_W, top - s.y0, MULLION_T],
        )?;
        u += MULLION_STEP;
    }
    let Some(ty0) = s.ty else {
        // The study's `s.y0 + s.ty` is NaN without `ty`, so its loop draws no terrace.
        return Ok(());
    };
    let (mut ty, mut tn) = (s.y0 + ty0, 0u32);
    while ty < top - TERRACE_TOP_CLEAR {
        terrace(t, rng, f, ty, tn)?;
        ty += TERRACE_STEP;
        tn += 1;
    }
    Ok(())
}

/// Terrace `tn` at `ty` on `f` (html lines 1045 to 1073).
fn terrace(t: &mut Tower, rng: &mut Lcg, f: &Edge, ty: f64, tn: u32) -> Result<()> {
    let w = f.l - TERRACE_SHORT;
    let um = f.l / HALVE;
    face_box(t, SITE_SLAB, Mat::Soffit, f, [um, ty, P / HALVE], [w, SLAB_H, P])?;
    for q in 0..SLAB_BRACKETS {
        let bu = um + w * (f64::from(q) / SLAB_BRACKET_SPANS - CENTRED) * SLAB_BRACKET_SPREAD;
        face_box(
            t,
            SITE_SLAB_BRACKET,
            Mat::Dark,
            f,
            [bu, ty - SLAB_BRACKET_DROP, P / HALVE - SLAB_BRACKET_IN],
            [SLAB_BRACKET_W, SLAB_BRACKET_H, P - DECK_SHORT],
        )?;
    }
    face_box(
        t,
        SITE_DECK,
        Mat::Pave,
        f,
        [um, ty + DECK_RISE, P / HALVE],
        [w - DECK_SHORT, DECK_H, P - DECK_SHORT],
    )?;
    face_box(
        t,
        SITE_NOSE,
        Mat::Line,
        f,
        [um, ty - NOSE_DROP, P + NOSE_OUT],
        [w, NOSE_H, NOSE_T],
    )?;
    face_box(
        t,
        SITE_FRONT_GUARD,
        Mat::Bglass,
        f,
        [um, ty + GUARD_Y, P - GUARD_IN],
        [w, GUARD_H, GUARD_T],
    )?;
    face_box(
        t,
        SITE_FRONT_GUARD,
        Mat::SigRail,
        f,
        [um, ty + RAIL_Y, P - GUARD_IN],
        [w, RAIL_H, RAIL_T],
    )?;
    for sd in SIDES {
        side(t, rng, f, ty, sd)?;
    }
    face_box(
        t,
        SITE_BED,
        Mat::Stone,
        f,
        [um, ty + BED_Y, P - BED_BACK],
        [w * BED_SHARE, BED_H, BED_D],
    )?;
    face_box(
        t,
        SITE_BED,
        Mat::Green,
        f,
        [um, ty + BED_GREEN_Y, P - BED_BACK],
        [w * BED_SHARE - BED_GREEN_SHORT, BED_GREEN_H, BED_GREEN_D],
    )?;
    for q in 0..TABLES {
        table(t, f, ty, tn, q)?;
    }
    for q in -BENCH_REACH..=BENCH_REACH {
        face_box(
            t,
            SITE_BENCH,
            Mat::Oak,
            f,
            [um + f64::from(q) * w * BENCH_SHARE, ty + BENCH_Y, BENCH_D],
            [BENCH_W, BENCH_H, BENCH_T],
        )?;
    }
    if tn.is_multiple_of(TURNS) {
        pergola(t, f, ty)?;
    }
    lift_stop::build(t, f, ty)
}

/// One side `sd` of the terrace at `ty` on `f` (html lines 1052 to 1055): the side guard, the planter and two trees.
fn side(t: &mut Tower, rng: &mut Lcg, f: &Edge, ty: f64, sd: f64) -> Result<()> {
    let w = f.l - TERRACE_SHORT;
    let um = f.l / HALVE;
    let gu = um + sd * (w / HALVE - GUARD_IN);
    face_box(
        t,
        SITE_SIDE_GUARD,
        Mat::Bglass,
        f,
        [gu, ty + GUARD_Y, P / HALVE],
        [GUARD_T, GUARD_H, P],
    )?;
    face_box(
        t,
        SITE_SIDE_GUARD,
        Mat::SigRail,
        f,
        [gu, ty + RAIL_Y, P / HALVE],
        [RAIL_T, RAIL_H, P],
    )?;
    let pu = um + sd * (w / HALVE - PLANTER_IN);
    face_box(
        t,
        SITE_PLANTER,
        Mat::Stone,
        f,
        [pu, ty + PLANTER_Y, P - PLANTER_BACK],
        [PLANTER_W, PLANTER_H, PLANTER_D],
    )?;
    let tp = fpt(f, pu, P - PLANTER_BACK);
    let r = PLANTER_TREE_R + rng.rnd() * TREE_R_SPREAD;
    at(t, SITE_PLANTER_TREE);
    t.tree(tp[0], ty + PLANTER_TREE_Y, tp[1], r)?;
    let tp = fpt(f, um + sd * (w / HALVE - BACK_TREE_IN), BACK_TREE_D);
    let r = BACK_TREE_R + rng.rnd() * TREE_R_SPREAD;
    at(t, SITE_BACK_TREE);
    t.tree(tp[0], ty + BACK_TREE_Y, tp[1], r)
}
