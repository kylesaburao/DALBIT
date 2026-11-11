//! The coplanar-face overlap test (z-fighting), ported from `studio/context/seoul_stadium_checks.py`'s `coplanar`: two
//! solids' faces that face the same way, lie in one plane within a tolerance and overlap in that plane by more than a
//! sliver of area.
//!
//! - Two faces face the same way when their outward unit normals' dot is at least `NORMAL_DOT` (`NORMAL_DOT` of
//!   `seoul_stadium_checks.py`, [`geom::solid::polyhedron::NORMAL_DOT`]; one way only, never up to sign, so faces
//!   touching back to back don't count).
//! - They lie in one plane when every corner of b's face is within `tol` of a's face's plane (one-sided, as the Python).
//! - Their overlap is the area of the intersection of the two faces projected onto a's plane (a's basis, `_basis`:
//!   `u = unit(n x helper)`, `v = n x u`, with the helper +x unless `|n.x|` is at least [`BASIS_HELPER_LIMIT`], then
//!   +y), by `poly::convex::clip_convex`.
//! - A pair of solids is tested only when their bounding boxes touch within `tol`, and its area is the first face pair's
//!   over `sliver`, in a's face order then b's (`_pair_overlap`).
//!
//! The tolerances are the caller's, read from Kit: `tol` is `Kit.Detail.COPLANAR_TOL` (`COPLANAR_TOL` of the Python)
//! and `sliver` is [`sliver_area`] of it (`SLIVER_AREA`, `COPLANAR_TOL` squared). A negative sliver is an error: faces
//! the test skips have area 0, which it would count as a hit.

use geom::solid::polyhedron::NORMAL_DOT;
use geom::solid::{Face, Polyhedron};
use geom::{Vec2, Vec3};
use poly::convex::clip_convex;
use poly::eps::MIN_POLYGON_SIDES;
use poly::polygon::area;

use crate::error::{Result, non_negative};

/// A face normal's `|x|` at or above this takes +y as the helper for its plane basis, else +x (`_basis` of
/// `seoul_stadium_checks.py`).
pub const BASIS_HELPER_LIMIT: f64 = 0.9;

/// One offending pair: indices `i < j` into the solids given, and the overlap area.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Offender {
    /// The first solid's index.
    pub i: usize,
    /// The second solid's index.
    pub j: usize,
    /// The first overlapping face pair's area.
    pub area: f64,
}

/// The smallest overlap that counts for a coplanar tolerance: a square one tolerance wide each way (`SLIVER_AREA` of
/// `seoul_stadium_checks.py`, `COPLANAR_TOL * COPLANAR_TOL`).
#[must_use]
pub fn sliver_area(coplanar_tol: f64) -> f64 {
    coplanar_tol * coplanar_tol
}

/// Two unit vectors spanning the plane square to the unit `n` (`_basis`).
fn basis(n: Vec3) -> (Vec3, Vec3) {
    let helper = if n.x.abs() < BASIS_HELPER_LIMIT {
        Vec3::X
    } else {
        Vec3::Y
    };
    let c = n.cross(helper);
    let u = c * (1.0 / c.length());
    (u, n.cross(u))
}

/// A face's corners in plan space.
fn corners(solid: &Polyhedron, face: &Face) -> Vec<Vec3> {
    face.vertices
        .iter()
        .filter_map(|&i| solid.vertices().get(i).copied())
        .collect()
}

/// The area two faces share when they face the same way in one plane within `tol`, else 0 (`_overlap`).
#[must_use]
pub fn face_overlap(a: &Polyhedron, fa: &Face, b: &Polyhedron, fb: &Face, tol: f64) -> f64 {
    if fa.normal.dot(fb.normal) < NORMAL_DOT {
        return 0.0;
    }
    let pb = corners(b, fb);
    if pb.iter().any(|p| (fa.normal.dot(*p) - fa.offset).abs() > tol) {
        return 0.0;
    }
    let (u, v) = basis(fa.normal);
    let flat = |pts: &[Vec3]| -> Vec<Vec2> { pts.iter().map(|p| Vec2::new(p.dot(u), p.dot(v))).collect() };
    let shared = clip_convex(&flat(&corners(a, fa)), &flat(&pb));
    if shared.len() < MIN_POLYGON_SIDES {
        return 0.0;
    }
    area(&shared)
}

/// The first face pair's overlap over `sliver`, in a's face order then b's, or `None` (`_pair_overlap`); pairs whose
/// bounding boxes don't touch within `tol` give `None` untested. An error when `tol` or `sliver` is negative or not
/// finite, or a bounding box can't be built.
pub fn coplanar_overlap(a: &Polyhedron, b: &Polyhedron, tol: f64, sliver: f64) -> Result<Option<f64>> {
    let tol = non_negative("coplanar_overlap", tol)?;
    let sliver = non_negative("coplanar_overlap", sliver)?;
    if !a.aabb()?.expand(tol)?.intersects(&b.aabb()?) {
        return Ok(None);
    }
    for fa in a.faces() {
        for fb in b.faces() {
            let shared = face_overlap(a, fa, b, fb, tol);
            if shared > sliver {
                return Ok(Some(shared));
            }
        }
    }
    Ok(None)
}

/// Every pair `i < j` of the solids with a coplanar overlap over `sliver` ([`coplanar_overlap`]), sorted by `(i, j)`
/// (`coplanar` of `seoul_stadium_checks.py` over solids already built; its 1-based row indices are these plus one).
/// The pairs come from a sweep along x over the bounding boxes grown by `tol`, so only touching pairs are tested.
pub fn coplanar(solids: &[Polyhedron], tol: f64, sliver: f64) -> Result<Vec<Offender>> {
    let tol = non_negative("coplanar", tol)?;
    let sliver = non_negative("coplanar", sliver)?;
    let boxes = solids
        .iter()
        .map(|s| s.aabb()?.expand(tol))
        .collect::<geom::Result<Vec<_>>>()?;
    let mut order: Vec<usize> = (0..solids.len()).collect();
    order.sort_by(|&p, &q| boxes[p].min().x.total_cmp(&boxes[q].min().x).then(p.cmp(&q)));
    let mut out = Vec::new();
    for (at, &p) in order.iter().enumerate() {
        for &q in &order[at + 1..] {
            if boxes[q].min().x > boxes[p].max().x {
                break;
            }
            if !boxes[p].intersects(&boxes[q]) {
                continue;
            }
            let (i, j) = (p.min(q), p.max(q));
            if let Some(area) = coplanar_overlap(&solids[i], &solids[j], tol, sliver)? {
                out.push(Offender { i, j, area });
            }
        }
    }
    out.sort_by(|a, b| a.i.cmp(&b.i).then(a.j.cmp(&b.j)));
    Ok(out)
}
