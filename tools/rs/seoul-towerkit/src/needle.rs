//! NEEDLE's courses and fin law (`seoul_tower_needle_spec.py` and `seoul_tower_needle_plan.fin_outline`): the numbers
//! the [`ProudLaw::NeedleFin`](seoul_core::facts::stone::ProudLaw::NeedleFin) law reads, so the law is exact at every
//! course boundary and at the fin's zero. NEEDLE's spec step reads them too.
//!
//! A fin's width is piecewise constant per course ([`width_at`]: item 7's taper at the course's mid-height, not the
//! table's width column), and its reach past the course's face is `max(0, fin_tip - width / 2)`, so the outline has
//! steps at the course boundaries and a kink at the reach's zero.

use geom::Vec2;

use crate::error::{Result, TowerKitError};
use crate::plan::{HALVES, py_max};

/// One of the massing's courses: `(z0, z1, width, chamfer share)`.
pub type Course = (f64, f64, f64, f64);

/// `seoul_tower_needle_spec.py:99` `COURSES`: the accepted massing's courses (Massing59_K x10), bottom up.
pub const COURSES: [Course; 20] = [
    (0.0, 144.0, 547.11, 0.15343),
    (144.0, 288.0, 541.34, 0.16029),
    (288.0, 432.0, 535.62, 0.16714),
    (432.0, 576.0, 529.85, 0.17400),
    (576.0, 720.0, 524.08, 0.18086),
    (750.0, 894.0, 517.11, 0.18916),
    (894.0, 1038.0, 511.36, 0.19601),
    (1038.0, 1182.0, 505.62, 0.20286),
    (1182.0, 1326.0, 499.83, 0.20973),
    (1326.0, 1470.0, 494.08, 0.21659),
    (1500.0, 1644.0, 487.12, 0.22488),
    (1644.0, 1788.0, 481.35, 0.23174),
    (1788.0, 1932.0, 475.59, 0.23860),
    (1932.0, 2076.0, 469.86, 0.24544),
    (2076.0, 2220.0, 464.09, 0.25231),
    (2250.0, 2400.0, 457.01, 0.26074),
    (2400.0, 2550.0, 451.01, 0.26788),
    (2550.0, 2700.0, 445.01, 0.27503),
    (2700.0, 2850.0, 438.99, 0.28218),
    (2850.0, 3000.0, 433.01, 0.28931),
];
pub use seoul_core::consts::needle::{SHAFT_FOOT, SHAFT_TOP, TOP_Z};
/// `seoul_tower_needle_spec.py:130` `FIN_THICK`: item 7.
pub const FIN_THICK: f64 = 120.0;
/// `seoul_tower_needle_spec.py:131` `FIN_PROJ`: item 7, at the street, tapering to 0 at the fin's top.
pub const FIN_PROJ: f64 = 140.0;
/// `seoul_tower_needle_spec.py:132` `FIN_TOPS`: item 7, the drum side first, then clockwise seen from above.
pub const FIN_TOPS: [f64; 4] = [2600.0, 2200.0, 1800.0, 1400.0];
/// `fin_normal`'s turns (`seoul_tower_needle_spec.py:244`): the drum side is the bearing plus a half turn (degrees).
const HALF_TURN_DEG: f64 = 180.0;
/// `fin_normal`'s turns (`seoul_tower_needle_spec.py:244`): each fin a quarter turn clockwise from the one before (degrees).
const QUARTER_TURN_DEG: f64 = 90.0;

/// `_lerp(a, b, z)`: `a + (b - a) * z / TOP_Z`.
fn lerp(a: f64, b: f64, z: f64) -> f64 {
    a + (b - a) * z / TOP_Z
}

/// `taper_at(z)`: item 7's straight taper, `SHAFT_FOOT` at the street to `SHAFT_TOP` at `TOP_Z`.
#[must_use]
pub fn taper_at(z: f64) -> f64 {
    lerp(SHAFT_FOOT, SHAFT_TOP, z)
}

/// `course_at(z)`: the course holding `z` (`z0 <= z < z1`); in a gap the course over it; the top course at and above
/// its top.
#[must_use]
pub fn course_at(z: f64) -> usize {
    COURSES.iter().position(|c| z < c.1).unwrap_or(COURSES.len() - 1)
}

/// `_mid(i)`: course `i`'s mid-height.
fn mid(i: usize) -> f64 {
    (COURSES[i].0 + COURSES[i].1) / HALVES
}

/// `width_at(z)`: the course's square width, item 7's taper at its mid-height.
#[must_use]
pub fn width_at(z: f64) -> f64 {
    taper_at(mid(course_at(z)))
}

/// `fin_proj(top, z)`: a fin's projection past the straight taper, 0 at and above its top.
#[must_use]
pub fn fin_proj(top: f64, z: f64) -> f64 {
    FIN_PROJ * py_max(0.0, 1.0 - z / top)
}

fn fin_top(k: usize) -> Result<f64> {
    FIN_TOPS.get(k).copied().ok_or(TowerKitError::NeedleFin { k })
}

/// `fin_tip(k, z)`: fin `k`'s outer line, its distance from the shaft's centre.
pub fn fin_tip(k: usize, z: f64) -> Result<f64> {
    Ok(taper_at(z) / HALVES + fin_proj(fin_top(k)?, z))
}

/// `fin_reach(k, z)`: fin `k`'s projection past its course's face at `z` (negative where the face stands past it).
pub fn fin_reach(k: usize, z: f64) -> Result<f64> {
    Ok(fin_tip(k, z)? - width_at(z) / HALVES)
}

/// `fin_normal(k, bearing)`: fin `k`'s outward face normal, the drum side turned `k` quarter turns clockwise.
#[must_use]
pub fn fin_normal(k: usize, bearing: f64) -> Vec2 {
    // k is a fin index (under FIN_TOPS' length), exact as f64.
    let a = (bearing + HALF_TURN_DEG - QUARTER_TURN_DEG * k as f64).to_radians();
    Vec2::new(a.cos(), a.sin())
}

/// `fin_outline(centre, bearing, k, z)` (no growth): fin `k`'s plan rectangle at `z`, `FIN_THICK` across, from the
/// centre out to its reach past its course's face (none where the face stands past its line).
pub fn fin_outline(centre: Vec2, bearing: f64, k: usize, z: f64) -> Result<Vec<Vec2>> {
    let n = fin_normal(k, bearing);
    let t = Vec2::new(-n.y, n.x);
    let h = FIN_THICK / HALVES;
    let tip = centre + n * (width_at(z) / HALVES + py_max(0.0, fin_reach(k, z)?));
    Ok(vec![centre + t * -h, tip + t * -h, tip + t * h, centre + t * h])
}
