//! NEEDLE's shaft as `buildNeedle` lays it out (html lines 869 to 878): the taper of its side and chamfer share, the
//! fins' tops and reach, the four zones, the plant floors, the pagoda tiers, and one course's measures.

use crate::study::poly::{Edge, EdgeTag, Poly, chamfer_rect, edges};

/// The halving divisor (`/ 2` throughout).
pub const HALF: f64 = 2.0;
/// The shaft's side at the street (html line 869, `550 - ...`).
const SIDE_FOOT: f64 = 550.0;
/// How much the side narrows over [`TAPER_SPAN`] (html line 869, `120 * y / 3000`).
const SIDE_TAPER: f64 = 120.0;
/// The height the taper of side and share is measured over (html line 869, `/ 3000`).
const TAPER_SPAN: f64 = 3000.0;
/// The chamfer's share of the side at the street (html line 869, `0.15 + ...`).
const SHARE_FOOT: f64 = 0.15;
/// How much the share grows over [`TAPER_SPAN`] (html line 869, `0.1429 * y / 3000`).
const SHARE_GROWTH: f64 = 0.1429;
/// The plan's turn: none (html line 877, `chamferRect(..., 0)`).
pub const NO_TURN: f64 = 0.0;
/// Each main edge's fin top, by edge index (html line 870, `finTop`; edge 6 faces +z, the arrival).
const FIN_TOP: [(usize, f64); 4] = [(0, 2200.0), (2, 1800.0), (4, 1400.0), (6, 2600.0)];
/// The fin's reach out from the shaft at the street (html line 871, `proj`).
const FIN_PROJ: f64 = 140.0;
/// The pier width by zone (html line 872, `PW`).
pub const PIER_W: [f64; 4] = [16.0, 13.0, 10.0, 7.0];
/// The glass's recess by zone (html line 872, `REC`).
pub const RECESS: [f64; 4] = [18.0, 14.0, 11.0, 8.0];
/// The fine verticals' spacing by zone (html line 872, `FS`).
pub const FINE_SPACING: [f64; 4] = [9.0, 7.0, 5.5, 4.0];
/// The plant floors, `[bottom, top]` (html line 873, `plants`).
pub const PLANT_FLOORS: [[f64; 2]; 8] = [
    [347.0, 375.0],
    [692.0, 720.0],
    [1097.0, 1125.0],
    [1442.0, 1470.0],
    [1847.0, 1875.0],
    [2192.0, 2220.0],
    [2597.0, 2625.0],
    [2972.0, 3000.0],
];
/// The pagoda tiers' roof levels, by course (html line 874, `roofs`).
const ROOFS: [(usize, f64); 3] = [(4, 720.0), (9, 1470.0), (14, 2220.0)];
/// The courses (html line 876, `k < 20`).
pub const COURSES: usize = 20;
/// A course's height (html line 877, `k * 150`, `y0 + 150`).
const COURSE_H: f64 = 150.0;
/// Courses per zone (html line 877, `Math.floor(k / 5)`); the last of each feathers (line 878, `k % 5 === 4`).
const COURSES_PER_ZONE: usize = 5;
/// The top of the base collar, where the first course's glass and piers start (html line 878, `k === 0 ? 130`).
const COLLAR_TOP: f64 = 130.0;
/// How far the piers stand behind the glass's recess (html line 878, `t = rec + 1`).
const PIER_BACK: f64 = 1.0;
/// The top zone (html lines 898 and 905, `z === 3`).
pub const TOP_ZONE: usize = 3;

/// `side(y)`: the shaft's side at height `y` (html line 869).
pub fn side(y: f64) -> f64 {
    SIDE_FOOT - SIDE_TAPER * y / TAPER_SPAN
}

/// `sh(y)`: the chamfer's share of the side at height `y` (html line 869).
fn share(y: f64) -> f64 {
    SHARE_FOOT + SHARE_GROWTH * y / TAPER_SPAN
}

/// `finTop[i]`: the fin top of main edge `i`, or `None` where the table has none.
pub fn fin_top(i: usize) -> Option<f64> {
    FIN_TOP.iter().find(|(at, _)| *at == i).map(|(_, top)| *top)
}

/// `proj(y, top)`: the fin's reach at `y` on a fin topping out at `top` (html line 871).
pub fn proj(y: f64, top: f64) -> f64 {
    FIN_PROJ * (1.0 - y / top)
}

/// `roofs[k]`: course `k`'s pagoda roof level, if it has one.
pub fn roof(k: usize) -> Option<f64> {
    ROOFS.iter().find(|(at, _)| *at == k).map(|(_, y)| *y)
}

/// One course's measures (html lines 877 to 879, 882).
pub struct Course {
    /// `k`: its index from the street.
    pub k: usize,
    /// `y0`: its foot.
    pub y0: f64,
    /// `y1`: its top.
    pub y1: f64,
    /// `z`: its zone.
    pub z: usize,
    /// `poly`: its plan at its foot.
    pub poly: Poly,
    /// `fs`: the plan's edges.
    pub fs: Vec<Edge>,
    /// `rec`: the glass's recess.
    pub rec: f64,
    /// `pw`: the pier width.
    pub pw: f64,
    /// `ya`: where its glass and piers start.
    pub ya: f64,
    /// `h`: their height.
    pub h: f64,
    /// `yc`: their middle.
    pub yc: f64,
    /// `t`: the piers' depth.
    pub t: f64,
    /// `feather`: whether its piers step back (the last course of a zone).
    pub feather: bool,
    /// `roofs[k]`: its pagoda roof level, if it has one.
    pub roof: Option<f64>,
    /// `half0`: half the side at its foot.
    pub half0: f64,
}

impl Course {
    /// Course `k`.
    pub fn new(k: usize) -> Self {
        let y0 = k as f64 * COURSE_H;
        let y1 = y0 + COURSE_H;
        let z = k / COURSES_PER_ZONE;
        let poly = chamfer_rect(side(y0), side(y0), share(y0), NO_TURN);
        let fs = edges(&poly);
        let rec = RECESS[z];
        let ya = if k == 0 { COLLAR_TOP } else { y0 };
        let h = y1 - ya;
        Self {
            k,
            y0,
            y1,
            z,
            poly,
            fs,
            rec,
            pw: PIER_W[z],
            ya,
            h,
            yc: (ya + y1) / HALF,
            t: rec + PIER_BACK,
            feather: k % COURSES_PER_ZONE == COURSES_PER_ZONE - 1,
            roof: roof(k),
            half0: side(y0) / HALF,
        }
    }
}

/// One face of a course (html line 884): its edge, whether it is a main face, its fin top and whether its piers part
/// for the fin.
pub struct Face<'a> {
    /// `f`: the edge.
    pub f: &'a Edge,
    /// `main`: a main face (not a chamfer).
    pub main: bool,
    /// `ft`: the fin top on a main face (`None` on a chamfer, where the study's `0` never passes its tests).
    pub ft: Option<f64>,
    /// `fin`: the fin runs up this course far enough for the piers to part round it.
    pub fin: bool,
}

/// How far below the fin's top the piers still part for it (html line 884, `y0 < ft - 40`).
const FIN_PIER_CLEAR: f64 = 40.0;

impl<'a> Face<'a> {
    /// Edge `f` of `course`.
    pub fn new(course: &Course, f: &'a Edge) -> Self {
        let main = f.tag == EdgeTag::Main;
        let ft = if main { fin_top(f.i) } else { None };
        let fin = ft.is_some_and(|ft| course.y0 < ft - FIN_PIER_CLEAR);
        Self { f, main, ft, fin }
    }
}
