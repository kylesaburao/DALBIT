//! A sky terrace's lift stop (html lines 1074 to 1086), on the leg's core in line with the park's lobby doors: a two-car
//! bank's portal, its two lit leaves under their light lines, the tteulsal side screens square to the face with their
//! posts, the waiting bench's sill between the doors, and the oak canopy with its light line.

use super::{HALVE, at, face_box};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;
use crate::study::pieces::grid_bars;
use crate::study::poly::{Edge, fpt};

/// The stop's floor over the terrace's slab (html line 1075, `vy = ty + 2.6`).
const FLOOR_RISE: f64 = 2.6;
/// The portal: centre height, depth out, width, height and thickness (html line 1076, `vy + 10.5, 0.6, 46, 21, 1.2`).
const PORTAL_Y: f64 = 10.5;
const PORTAL_D: f64 = 0.6;
const PORTAL_W: f64 = 46.0;
const PORTAL_H: f64 = 21.0;
const PORTAL_T: f64 = 1.2;
/// The threshold: centre height, depth out, height and depth, the portal's width (html line 1077, `vy + 0.15, 8.5, 46,
/// 0.3, 16`).
const SILL_Y: f64 = 0.15;
const SILL_D: f64 = 8.5;
const SILL_H: f64 = 0.3;
const SILL_T: f64 = 16.0;
/// The two sides of the bank (html line 1078, `[-1, 1]`).
const SIDES: [f64; 2] = [-1.0, 1.0];
/// A lit leaf: its offset from the middle, centre height, depth out, width, height and thickness (html line 1079,
/// `um + sd * 15.5, vy + 8.5, 1.45, 11, 17, 0.5`).
const LEAF_U: f64 = 15.5;
const LEAF_Y: f64 = 8.5;
const LEAF_D: f64 = 1.45;
const LEAF_W: f64 = 11.0;
const LEAF_H: f64 = 17.0;
const LEAF_T: f64 = 0.5;
/// The leaf's light line: its centre height and height, the leaf's width and thickness (html line 1080, `vy + 18.4`,
/// `0.8`).
const LEAF_LINE_Y: f64 = 18.4;
const LEAF_LINE_H: f64 = 0.8;
/// The side screen: its offset from the middle (html lines 1081 and 1083, `um + sd * 24`), where it starts along the
/// face (`fpt(..., 0)`), and its tteulsal's run out from the face, height, cell, depth, bar width and thickness (line
/// 1082, `1.5, 15.5, vy, vy + 21, 7, 0, 0.8, 1.2`).
const SCREEN_U: f64 = 24.0;
const ON_FACE: f64 = 0.0;
const SCREEN_OUT0: f64 = 1.5;
const SCREEN_OUT1: f64 = 15.5;
const SCREEN_H: f64 = 21.0;
const SCREEN_CELL: f64 = 7.0;
const SCREEN_D: f64 = 0.0;
const SCREEN_BW: f64 = 0.8;
const SCREEN_BT: f64 = 1.2;
/// The screen's post at its outer end: centre height, depth out, section and height (html line 1083, `vy + 10.5, 16.2,
/// 1.8, 21, 1.8`).
const POST_Y: f64 = 10.5;
const POST_D: f64 = 16.2;
const POST_W: f64 = 1.8;
const POST_H: f64 = 21.0;
/// The canopy: centre height, depth out, width, thickness and depth (html line 1085, `vy + 22, 8.5, 54, 1.4, 17`).
const CANOPY_Y: f64 = 22.0;
const CANOPY_D: f64 = 8.5;
const CANOPY_W: f64 = 54.0;
const CANOPY_H: f64 = 1.4;
const CANOPY_T: f64 = 17.0;
/// The canopy's light line: centre height, depth out and section (html line 1086, `vy + 21.4, 17.3, 54, 0.6, 0.6`).
const CANOPY_LINE_Y: f64 = 21.4;
const CANOPY_LINE_D: f64 = 17.3;
const CANOPY_LINE_S: f64 = 0.6;

/// The html lines of the stop's drawing calls.
pub const SITE_PORTAL: u32 = 1076;
const SITE_SILL: u32 = 1077;
const SITE_LEAF: u32 = 1079;
const SITE_LEAF_LINE: u32 = 1080;
const SITE_SCREEN: u32 = 1082;
const SITE_POST: u32 = 1083;
const SITE_CANOPY: u32 = 1085;
const SITE_CANOPY_LINE: u32 = 1086;

/// The lift stop of the terrace at `ty` on the inner face `f` (html lines 1075 to 1086).
pub(super) fn build(t: &mut Tower, f: &Edge, ty: f64) -> Result<()> {
    let um = f.l / HALVE;
    let vy = ty + FLOOR_RISE;
    face_box(
        t,
        SITE_PORTAL,
        Mat::Dark,
        f,
        [um, vy + PORTAL_Y, PORTAL_D],
        [PORTAL_W, PORTAL_H, PORTAL_T],
    )?;
    face_box(
        t,
        SITE_SILL,
        Mat::Stone,
        f,
        [um, vy + SILL_Y, SILL_D],
        [PORTAL_W, SILL_H, SILL_T],
    )?;
    for sd in SIDES {
        side(t, f, vy, sd)?;
    }
    face_box(
        t,
        SITE_CANOPY,
        Mat::Oak,
        f,
        [um, vy + CANOPY_Y, CANOPY_D],
        [CANOPY_W, CANOPY_H, CANOPY_T],
    )?;
    face_box(
        t,
        SITE_CANOPY_LINE,
        Mat::Line,
        f,
        [um, vy + CANOPY_LINE_Y, CANOPY_LINE_D],
        [CANOPY_W, CANOPY_LINE_S, CANOPY_LINE_S],
    )
}

/// Side `sd` of the stop at floor `vy` on `f` (html lines 1079 to 1083): the leaf, its light line, the side screen and
/// its post.
fn side(t: &mut Tower, f: &Edge, vy: f64, sd: f64) -> Result<()> {
    let um = f.l / HALVE;
    let lu = um + sd * LEAF_U;
    face_box(
        t,
        SITE_LEAF,
        Mat::Hanji,
        f,
        [lu, vy + LEAF_Y, LEAF_D],
        [LEAF_W, LEAF_H, LEAF_T],
    )?;
    face_box(
        t,
        SITE_LEAF_LINE,
        Mat::Line,
        f,
        [lu, vy + LEAF_LINE_Y, LEAF_D],
        [LEAF_W, LEAF_LINE_H, LEAF_T],
    )?;
    let su = um + sd * SCREEN_U;
    // The study's face `vg` (html line 1081): only its start, direction and normal, the three fields `fbox` reads; the
    // rest are `f`'s, which nothing reads through it.
    let vg = Edge {
        a: fpt(f, su, ON_FACE),
        e: f.n,
        n: [f.e[0] * sd, f.e[1] * sd],
        ..*f
    };
    at(t, SITE_SCREEN);
    grid_bars(
        t,
        Mat::Bronze,
        &vg,
        SCREEN_OUT0,
        SCREEN_OUT1,
        vy,
        vy + SCREEN_H,
        SCREEN_CELL,
        SCREEN_D,
        SCREEN_BW,
        SCREEN_BT,
    )?;
    face_box(
        t,
        SITE_POST,
        Mat::Dark,
        f,
        [su, vy + POST_Y, POST_D],
        [POST_W, POST_H, POST_W],
    )
}
