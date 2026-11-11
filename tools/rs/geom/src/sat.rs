//! Overlap of two convex polyhedra by the separating axis theorem, with `studio/context/seoul_stadium_checks.py`'s
//! `solids` semantics:
//!
//! - the pair is tested only when their bounding boxes overlap by more than `tol` on every plan axis;
//! - the axes are a's face normals, b's, then the cross products of a's and b's edge directions (pairs whose cross is
//!   under [`AXIS_EPS`] are parallel and give none), each direction once up to sign
//!   ([`crate::solid::polyhedron::NORMAL_DOT`]);
//! - on each axis the overlap is `min(a1, b1) - max(a0, b0)` of the two spans: the pair is apart, or only touching,
//!   when some axis overlaps them by at most `tol` (so coplanar faces, and contact within the tolerance, aren't an
//!   overlap);
//! - otherwise the depth is the least overlap over those axes, and the axis is the first giving it, pointed from a
//!   toward b.
//!
//! The depth is that span-intersection length, as the Python reports it: when one span lies inside the other it is
//! less than the distance that would part them (`min(a1 - b0, b1 - a0)`).

use crate::error::{Result, non_negative};
use crate::solid::Solid;
use crate::solid::polyhedron::{AXIS_EPS, Polyhedron, add_axis};
use crate::vec::Vec3;

/// Two solids' overlap: how deep (studs, along `axis`) and the axis (a unit vector from a toward b).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Overlap {
    /// The least overlap over the axes.
    pub depth: f64,
    /// The axis giving it, pointed from a toward b.
    pub axis: Vec3,
}

/// The overlap of two polyhedra deeper than `tol`, or `None` when they are apart or only touch (module doc). An error
/// when `tol` is negative or not finite.
pub fn overlap(a: &Polyhedron, b: &Polyhedron, tol: f64) -> Result<Option<Overlap>> {
    let tol = non_negative("sat::overlap", tol)?;
    let (ba, bb) = (a.aabb()?, b.aabb()?);
    for axis in [Vec3::X, Vec3::Y, Vec3::Z] {
        let span = |lo: Vec3, hi: Vec3| (lo.dot(axis), hi.dot(axis));
        if axis_overlap(span(ba.min(), ba.max()), span(bb.min(), bb.max())) <= tol {
            return Ok(None);
        }
    }
    Ok(least(a, b, Some(tol)))
}

/// [`overlap`] of two solids' polyhedra ([`Solid::polyhedron`]: a cylinder by its circumscribed prism); an error for a
/// ball or capsule.
pub fn overlap_solids(a: &Solid, b: &Solid, tol: f64) -> Result<Option<Overlap>> {
    overlap(&a.polyhedron()?, &b.polyhedron()?, tol)
}

/// The least overlap of two polyhedra over every SAT axis and the first axis giving it (pointed from a toward b), with
/// no bounding-box test and no early stop: negative when they are apart. `None` only when there is no axis.
#[must_use]
pub fn least_overlap(a: &Polyhedron, b: &Polyhedron) -> Option<Overlap> {
    least(a, b, None)
}

/// The least distance that parts two polyhedra, over every SAT axis: per axis `min(a1 - b0, b1 - a0)`, the shorter way
/// b moves along it to clear a, and the axis pointed the way b moves (so moving b by `depth` along `axis` leaves the
/// two only touching). For convex polyhedra this is their penetration depth (the least such move is along a SAT
/// axis); negative when they are apart. `None` only when there is no axis.
#[must_use]
pub fn least_parting(a: &Polyhedron, b: &Polyhedron) -> Option<Overlap> {
    let mut best: Option<Overlap> = None;
    for axis in axes(a, b) {
        let (sa, sb) = (a.span(axis), b.span(axis));
        let (forward, back) = (sa.1 - sb.0, sb.1 - sa.0);
        let (depth, axis) = if forward <= back {
            (forward, axis)
        } else {
            (back, -axis)
        };
        if best.is_none_or(|o| depth < o.depth) {
            best = Some(Overlap { depth, axis });
        }
    }
    best
}

/// The least overlap over the axes; with `stop`, `None` as soon as an axis overlaps by at most it.
fn least(a: &Polyhedron, b: &Polyhedron, stop: Option<f64>) -> Option<Overlap> {
    let mut best: Option<Overlap> = None;
    for axis in axes(a, b) {
        let (sa, sb) = (a.span(axis), b.span(axis));
        let depth = axis_overlap(sa, sb);
        if stop.is_some_and(|tol| depth <= tol) {
            return None;
        }
        if best.is_none_or(|o| depth < o.depth) {
            let toward_b = sb.0 + sb.1 >= sa.0 + sa.1;
            best = Some(Overlap {
                depth,
                axis: if toward_b { axis } else { -axis },
            });
        }
    }
    best
}

/// The SAT axes in the Python's order: a's face normals, b's, then the edge cross products.
fn axes(a: &Polyhedron, b: &Polyhedron) -> Vec<Vec3> {
    let mut out = a.face_axes();
    out.extend(b.face_axes());
    let (ea, eb) = (a.edge_directions(), b.edge_directions());
    let mut crosses = Vec::new();
    for p in &ea {
        for q in &eb {
            let c = p.cross(*q);
            if c.length() > AXIS_EPS
                && let Ok(unit) = c.normalise()
            {
                add_axis(&mut crosses, unit);
            }
        }
    }
    out.extend(crosses);
    out
}

/// `min(a1, b1) - max(a0, b0)`: how far two spans overlap (negative when apart).
fn axis_overlap(a: (f64, f64), b: (f64, f64)) -> f64 {
    a.1.min(b.1) - a.0.max(b.0)
}
