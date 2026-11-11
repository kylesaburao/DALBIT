//! Building convex polyhedra from points (the hull) and from planes (the polytope they bound), and growing one by moving
//! its face planes out.
//!
//! The hull is found by plane enumeration, as `seoul_stadium_checks._faces` finds a part's faces: every plane through
//! three of the points with no point outside it (within [`PLANE_EPS`] of the points' size) is a face, holding every
//! point on it. It is exact and robust for the few points a part or keep-out has, O(n^4), so it caps the point count at
//! [`HULL_MAX_POINTS`].

use std::collections::BTreeSet;

use crate::error::{GeomError, Result};
use crate::solid::polyhedron::{Face, MIN_FACE_VERTICES, MIN_SOLID_FACES, Polyhedron, centroid};
use crate::vec::Vec3;

/// A point this close to a candidate face plane, relative to the solid's size, lies on it (`PLANE_EPS` of
/// `studio/context/seoul_stadium_checks.py`).
pub const PLANE_EPS: f64 = 1e-9;
/// The most points [`hull`] takes: plane enumeration is O(n^4).
pub const HULL_MAX_POINTS: usize = 128;
/// The least scale [`PLANE_EPS`] is taken of for planes, studs (planes through the origin still get a tolerance).
const PLANE_MIN_SCALE: f64 = 1.0;
/// Three planes whose normals' triple product is under this give no single corner.
const PLANE_DET_EPS: f64 = 1e-12;
/// A basis helper is swapped when the normal's x part is above this (`seoul_stadium_checks._basis`).
const BASIS_SWAP: f64 = 0.9;

/// A plane `normal . p = offset`, `normal` a unit vector pointing out of the solid it bounds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Plane {
    /// The outward unit normal.
    pub normal: Vec3,
    /// `normal . p` on the plane.
    pub offset: f64,
}

/// The convex hull of the points (module doc). An error when there are more than [`HULL_MAX_POINTS`], a point isn't
/// finite, or they bound no volume.
pub fn hull(points: &[Vec3]) -> Result<Polyhedron> {
    const WHAT: &str = "hull";
    if points.len() > HULL_MAX_POINTS {
        return Err(GeomError::TooManyPoints {
            what: WHAT,
            count: points.len(),
            cap: HULL_MAX_POINTS,
        });
    }
    if !points.iter().all(|p| p.is_finite()) {
        return Err(GeomError::NonFinite { what: WHAT });
    }
    let pts = distinct(points);
    let size = pts
        .iter()
        .flat_map(|a| pts.iter().map(move |b| a.distance(*b)))
        .fold(0.0, f64::max);
    let eps = PLANE_EPS * size;
    let mut seen: BTreeSet<Vec<usize>> = BTreeSet::new();
    let mut planes: Vec<(Plane, Vec<usize>)> = Vec::new();
    for (i, &p) in pts.iter().enumerate() {
        for (j, &q) in pts.iter().enumerate().skip(i + 1) {
            for &r in pts.iter().skip(j + 1) {
                let raw = (q - p).cross(r - p);
                if raw.length() <= eps * size {
                    continue;
                }
                let Some((plane, on)) = face_plane(&pts, p, raw, eps)? else {
                    continue;
                };
                if seen.insert(on.clone()) {
                    planes.push((plane, on));
                }
            }
        }
    }
    assemble(pts, planes, WHAT)
}

/// The plane through `p` with normal along `raw` when no point lies outside it, turned outward, with the points on it.
fn face_plane(pts: &[Vec3], p: Vec3, raw: Vec3, eps: f64) -> Result<Option<(Plane, Vec<usize>)>> {
    let mut n = raw.normalise()?;
    let (mut lo, mut hi) = (0.0_f64, 0.0_f64);
    for q in pts {
        let d = n.dot(*q - p);
        lo = lo.min(d);
        hi = hi.max(d);
        if lo < -eps && hi > eps {
            return Ok(None);
        }
    }
    if hi <= eps && lo >= -eps {
        return Err(GeomError::Degenerate { what: "hull" });
    }
    if hi > eps {
        n = -n;
    }
    let on = pts
        .iter()
        .enumerate()
        .filter(|(_, q)| n.dot(**q - p).abs() <= eps)
        .map(|(m, _)| m)
        .collect();
    Ok(Some((
        Plane {
            normal: n,
            offset: n.dot(p),
        },
        on,
    )))
}

/// The polytope the planes bound (every corner where three planes meet and no plane is crossed). An error when a plane
/// isn't finite or they bound no volume.
pub fn from_planes(planes: &[Plane]) -> Result<Polyhedron> {
    const WHAT: &str = "from_planes";
    if !planes.iter().all(|p| p.normal.is_finite() && p.offset.is_finite()) {
        return Err(GeomError::NonFinite { what: WHAT });
    }
    let scale = planes.iter().fold(PLANE_MIN_SCALE, |m, p| m.max(p.offset.abs()));
    let eps = PLANE_EPS * scale;
    let mut corners: Vec<Vec3> = Vec::new();
    for (i, a) in planes.iter().enumerate() {
        for (j, b) in planes.iter().enumerate().skip(i + 1) {
            for c in planes.iter().skip(j + 1) {
                let Some(x) = meet(a, b, c) else { continue };
                if planes.iter().all(|p| p.normal.dot(x) <= p.offset + eps) {
                    corners.push(x);
                }
            }
        }
    }
    let pts = merge_close(&corners, eps);
    let faces = planes
        .iter()
        .map(|p| {
            let on = pts
                .iter()
                .enumerate()
                .filter(|(_, q)| (p.normal.dot(**q) - p.offset).abs() <= eps);
            (*p, on.map(|(m, _)| m).collect::<Vec<_>>())
        })
        .collect();
    assemble(pts, faces, WHAT)
}

/// The polyhedron with every face plane moved out by `clearance` (a superset of the solid grown by a ball of that
/// radius: equal to it on the faces, larger near edges and corners).
pub fn offset_faces(poly: &Polyhedron, clearance: f64) -> Result<Polyhedron> {
    let planes: Vec<Plane> = poly
        .faces()
        .iter()
        .map(|f| Plane {
            normal: f.normal,
            offset: f.offset + clearance,
        })
        .collect();
    from_planes(&planes)
}

/// The corner where three planes meet, if they meet in one point.
fn meet(a: &Plane, b: &Plane, c: &Plane) -> Option<Vec3> {
    let bc = b.normal.cross(c.normal);
    let det = a.normal.dot(bc);
    if det.abs() < PLANE_DET_EPS {
        return None;
    }
    let x = (bc * a.offset + c.normal.cross(a.normal) * b.offset + a.normal.cross(b.normal) * c.offset) * (1.0 / det);
    x.is_finite().then_some(x)
}

/// The points without exact repeats, in first-seen order.
fn distinct(points: &[Vec3]) -> Vec<Vec3> {
    let mut out: Vec<Vec3> = Vec::new();
    for p in points {
        if !out.contains(p) {
            out.push(*p);
        }
    }
    out
}

/// The points with any within `eps` of an earlier one dropped.
fn merge_close(points: &[Vec3], eps: f64) -> Vec<Vec3> {
    let mut out: Vec<Vec3> = Vec::new();
    for p in points {
        if out.iter().all(|q| q.distance(*p) > eps) {
            out.push(*p);
        }
    }
    out
}

/// The polyhedron from its points and its face planes with the points on each: faces with fewer than three points are
/// dropped, the points on no face are dropped, and each face's points are put in boundary order.
fn assemble(pts: Vec<Vec3>, planes: Vec<(Plane, Vec<usize>)>, what: &'static str) -> Result<Polyhedron> {
    let planes: Vec<_> = planes
        .into_iter()
        .filter(|(_, on)| on.len() >= MIN_FACE_VERTICES)
        .collect();
    let used: BTreeSet<usize> = planes.iter().flat_map(|(_, on)| on.iter().copied()).collect();
    if planes.len() < MIN_SOLID_FACES || used.len() < MIN_SOLID_FACES {
        return Err(GeomError::Degenerate { what });
    }
    let remap: Vec<Option<usize>> = (0..pts.len())
        .map(|i| used.contains(&i).then(|| used.range(..i).count()))
        .collect();
    let vertices: Vec<Vec3> = used.iter().filter_map(|&i| pts.get(i).copied()).collect();
    let mut faces = Vec::with_capacity(planes.len());
    for (plane, on) in planes {
        let idx: Vec<usize> = on.iter().filter_map(|&i| remap.get(i).copied().flatten()).collect();
        faces.push(Face {
            normal: plane.normal,
            offset: plane.offset,
            vertices: ordered(&vertices, &idx, plane.normal),
        });
    }
    Ok(Polyhedron::from_parts(vertices, faces))
}

/// The face's corner indices in boundary order, counter-clockwise about `n` (by angle round their centre).
fn ordered(points: &[Vec3], idx: &[usize], n: Vec3) -> Vec<usize> {
    let pts: Vec<Vec3> = idx.iter().filter_map(|&i| points.get(i).copied()).collect();
    let c = centroid(&pts);
    let (u, v) = basis(n);
    let mut keyed: Vec<(f64, usize)> = idx
        .iter()
        .filter_map(|&i| points.get(i).map(|p| ((*p - c).dot(v).atan2((*p - c).dot(u)), i)))
        .collect();
    keyed.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
    keyed.into_iter().map(|(_, i)| i).collect()
}

/// Two unit vectors spanning the plane normal to the unit `n`, with `u x v = n` (`seoul_stadium_checks._basis`).
pub(crate) fn basis(n: Vec3) -> (Vec3, Vec3) {
    let helper = if n.x.abs() < BASIS_SWAP { Vec3::X } else { Vec3::Y };
    let u = n.cross(helper);
    let u = u * (1.0 / u.length());
    (u, n.cross(u))
}
