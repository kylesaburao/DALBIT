//! Triangles as wedges, as `studio/context/seoul_towers_rows.py` places them: a right triangle is one wedge, and any
//! triangle is two, split at the foot of the altitude onto its longest side.
//!
//! A wedge with its right angle at `corner` has local `w` (up) along the leg `corner -> a`, local `v` along the leg
//! `corner -> b` and `u = v x w` across, so `a` is the top of its full-height face and `b` the far end of its bottom
//! (`crate::solid::block`'s wedge shape). With `inside` the slab lies on that point's side of the triangle's plane,
//! its other face on the plane; without, it is centred on the plane.

use crate::error::{GeomError, Result};
use crate::frame::Frame;
use crate::mat3::Mat3;
use crate::solid::block::Wedge;
use crate::vec::Vec3;

/// Studs: a wedge side shorter than this is degenerate (the tables keep 3 places): `MIN_LEG` of
/// `studio/context/seoul_towers_rows.py`.
pub const MIN_LEG: f64 = 1e-2;
/// A right triangle's legs' unit vectors' dot product at most this (square): `RIGHT_TOL` of
/// `studio/context/seoul_towers_rows.py`.
pub const RIGHT_TOL: f64 = 1e-6;
/// A triangle's corners.
const CORNERS: usize = 3;

/// The right triangle with its right angle at `corner` and legs to `a` and `b`, as one wedge `thickness` thick (module
/// doc). An error when a leg is under [`MIN_LEG`] or the legs aren't square within [`RIGHT_TOL`].
pub fn right_triangle(corner: Vec3, a: Vec3, b: Vec3, thickness: f64, inside: Option<Vec3>) -> Result<Wedge> {
    const WHAT: &str = "right_triangle";
    let (up, along) = (a - corner, b - corner);
    let (h, run) = (up.length(), along.length());
    if !(h >= MIN_LEG && run >= MIN_LEG) {
        return Err(GeomError::InvalidValue {
            what: WHAT,
            value: h.min(run),
        });
    }
    let (w, v) = (up * (1.0 / h), along * (1.0 / run));
    if w.dot(v).abs() > RIGHT_TOL {
        return Err(GeomError::InvalidValue {
            what: WHAT,
            value: w.dot(v),
        });
    }
    wedge(corner, w, h, v, run, thickness, inside)
}

/// The triangle `abc` as two wedges `thickness` thick (module doc). An error when the triangle is degenerate or a half
/// would have a side under [`MIN_LEG`] (a near-right triangle), so a caller's count of two always holds.
pub fn triangle(a: Vec3, b: Vec3, c: Vec3, thickness: f64, inside: Option<Vec3>) -> Result<[Wedge; 2]> {
    const WHAT: &str = "triangle";
    let pts = [a, b, c];
    let at = |k: usize| pts.get(k % CORNERS).copied().unwrap_or(a);
    let opposite = |k: usize| at(k + 2).distance(at(k + 1));
    // The apex faces the longest side (the first on a tie, as Python's index of the max).
    let apex_at = (0..CORNERS).fold(0, |best, k| if opposite(k) > opposite(best) { k } else { best });
    let (apex, b, c) = (at(apex_at), at(apex_at + 1), at(apex_at + 2));
    let base = (c - b).normalise()?;
    let foot = b + base * (apex - b).dot(base);
    let height = apex.distance(foot);
    if height.is_nan() || height < MIN_LEG {
        return Err(GeomError::InvalidValue {
            what: WHAT,
            value: height,
        });
    }
    let w = (apex - foot) * (1.0 / height);
    let half = |end: Vec3| -> Result<Wedge> {
        let run = end.distance(foot);
        if run.is_nan() || run < MIN_LEG {
            return Err(GeomError::InvalidValue { what: WHAT, value: run });
        }
        wedge(foot, w, height, (end - foot) * (1.0 / run), run, thickness, inside)
    };
    Ok([half(b)?, half(c)?])
}

/// The wedge with its right angle at `corner`, `w` up the `h` leg and `v` along the `run` leg (unit vectors).
fn wedge(corner: Vec3, w: Vec3, h: f64, v: Vec3, run: f64, thickness: f64, inside: Option<Vec3>) -> Result<Wedge> {
    let u = v.cross(w).normalise()?;
    let shift = match inside {
        Some(p) => u * (if (p - corner).dot(u) > 0.0 { 0.5 } else { -0.5 } * thickness),
        None => Vec3::ZERO,
    };
    let centre = corner + w * (0.5 * h) + v * (0.5 * run) + shift;
    let frame = Frame {
        position: centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    Wedge::new(frame, Vec3::new(thickness, run, h))
}
