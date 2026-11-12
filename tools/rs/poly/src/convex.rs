//! Convex polygons: the convexity test and its validating form, side normals, SAT overlap, half-plane and convex
//! clipping (Sutherland-Hodgman), the hull of points, and the distance between two convex polygons.

use geom::Vec2;
use geom::pymath::hypot;

use crate::eps::{AREA_EPS, CONVEX_EPS, EDGE_EPS, MIN_POLYGON_SIDES};
use crate::error::{PolyError, Result, finite_points};
use crate::locate::boundary_distance;
use crate::polygon::{area, ccw, cross3, drop_repeats, sides, signed_area, turn_cross};

/// Whether a counter-clockwise polygon is convex: no turn to the right beyond `eps` as a cross product (`is_convex` of
/// `seoul_landscape_geom.py`; [`CONVEX_EPS`] is its default).
#[must_use]
pub fn is_convex(poly: &[Vec2], eps: f64) -> bool {
    let n = poly.len();
    (0..n).all(|i| turn_cross(poly[(i + n - 2) % n], poly[(i + n - 1) % n], poly[i]) >= -eps)
}

/// The polygon counter-clockwise, its repeated corners dropped, checked convex (`convex_ccw` of
/// `seoul_stadium_geom.py`): an error when a corner isn't finite, fewer than three corners are left, its area is under
/// [`AREA_EPS`], or a turn goes right by more than [`AREA_EPS`] as a cross product.
pub fn convex_ccw(points: &[Vec2]) -> Result<Vec<Vec2>> {
    const WHAT: &str = "convex_ccw";
    finite_points(WHAT, points)?;
    let pts = ccw(&drop_repeats(points));
    if pts.len() < MIN_POLYGON_SIDES {
        return Err(PolyError::TooFewPoints {
            what: WHAT,
            count: pts.len(),
        });
    }
    if area(&pts) < AREA_EPS {
        return Err(PolyError::ZeroArea { what: WHAT });
    }
    let n = pts.len();
    if (0..n).any(|i| cross3(pts[i], pts[(i + 1) % n], pts[(i + 2) % n]) < -AREA_EPS) {
        return Err(PolyError::NotConvex { what: WHAT });
    }
    Ok(pts)
}

/// One side's outward unit normal and offset: outside is `normal . p > offset`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Edge {
    /// The outward unit normal.
    pub normal: Vec2,
    /// `normal . p` on the side.
    pub offset: f64,
}

/// The outward normal and offset of each side of a counter-clockwise convex polygon, skipping sides shorter than
/// [`EDGE_EPS`] (`edges` of `seoul_landscape_geom.py`).
#[must_use]
pub fn edges(poly: &[Vec2]) -> Vec<Edge> {
    sides(poly)
        .filter_map(|(a, b)| {
            let d = b - a;
            let ln = d.length();
            (ln > EDGE_EPS).then(|| {
                let normal = Vec2::new(d.y / ln, -d.x / ln);
                Edge {
                    normal,
                    offset: normal.dot(a),
                }
            })
        })
        .collect()
}

/// The least and greatest `axis . p` over the points.
fn span(points: &[Vec2], axis: Vec2) -> (f64, f64) {
    points.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), p| {
        let d = axis.dot(*p);
        (lo.min(d), hi.max(d))
    })
}

/// Whether two convex polygons (either winding) overlap by more than `-grow` on every side normal of both (SAT):
/// `grow` 0 counts touching as apart, a positive `grow` counts a gap under it as an overlap (`overlap` of
/// `seoul_landscape_geom.py`).
#[must_use]
pub fn overlap(a: &[Vec2], b: &[Vec2], grow: f64) -> bool {
    for poly in [a, b] {
        for e in edges(&ccw(poly)) {
            let (a0, a1) = span(a, e.normal);
            let (b0, b1) = span(b, e.normal);
            if a1 + grow <= b0 || b1 + grow <= a0 {
                return false;
            }
        }
    }
    true
}

/// Whether two convex polygons overlap or touch: no side normal separates them strictly (`_convex_overlap` of
/// `seoul_roof_geom.py`).
#[must_use]
pub fn convex_meet(a: &[Vec2], b: &[Vec2]) -> bool {
    for poly in [a, b] {
        for (p, q) in sides(poly) {
            let axis = (q - p).perp();
            let (a0, a1) = span(a, axis);
            let (b0, b1) = span(b, axis);
            if a1 < b0 || b1 < a0 {
                return false;
            }
        }
    }
    true
}

/// Whether `p` stands at least `margin` inside every side of the convex polygon (either winding); a negative margin
/// allows that far outside (`inside_convex` of `seoul_stadium_geom.py`).
#[must_use]
pub fn inside_convex(poly: &[Vec2], p: Vec2, margin: f64) -> bool {
    sides(&ccw(poly)).all(|(a, b)| cross3(a, b, p) / (b - a).length() >= margin)
}

/// The convex polygon cut to the half-plane `n . p <= c` (Sutherland-Hodgman), possibly empty or fewer than three
/// corners where it only touches (`clip_half` of `seoul_landscape_geom.py`).
#[must_use]
pub fn clip_half(poly: &[Vec2], n: Vec2, c: f64) -> Vec<Vec2> {
    let mut out = Vec::with_capacity(poly.len() + 1);
    let Some(&last) = poly.last() else {
        return out;
    };
    let mut a = last;
    for &b in poly {
        let (sa, sb) = (n.dot(a) - c, n.dot(b) - c);
        if sa <= 0.0 {
            out.push(a);
        }
        if sa * sb < 0.0 {
            out.push(a.lerp(b, sa / (sa - sb)));
        }
        a = b;
    }
    out
}

/// The subject cut to the left of the directed line `p`-`q` (on it included): `_clip_half_plane` of
/// `seoul_stadium_geom.py`.
fn clip_left(subject: &[Vec2], p: Vec2, q: Vec2) -> Vec<Vec2> {
    let mut out = Vec::with_capacity(subject.len() + 1);
    for (a, b) in sides(subject) {
        let (da, db) = (cross3(p, q, a), cross3(p, q, b));
        if da >= 0.0 {
            out.push(a);
        }
        if (da >= 0.0) != (db >= 0.0) {
            out.push(a.lerp(b, da / (da - db)));
        }
    }
    out
}

/// The intersection of two convex polygons (either winding), counter-clockwise; fewer than three corners when they
/// only touch or are apart (`clip_convex` of `seoul_stadium_geom.py`).
#[must_use]
pub fn clip_convex(subject: &[Vec2], clip: &[Vec2]) -> Vec<Vec2> {
    let mut result = if signed_area(subject) >= 0.0 {
        subject.to_vec()
    } else {
        subject.iter().rev().copied().collect()
    };
    let c: Vec<Vec2> = if signed_area(clip) >= 0.0 {
        clip.to_vec()
    } else {
        clip.iter().rev().copied().collect()
    };
    for (p, q) in sides(&c) {
        if result.is_empty() {
            break;
        }
        result = clip_left(&result, p, q);
    }
    result
}

/// The convex hull of the points, counter-clockwise from the lowest-x (then lowest-y) corner, by the monotone chain;
/// points on a hull side are dropped, and fewer than three distinct points come back as they are, sorted. Unlike
/// `convex_hull` of `seoul_landscape_geom.py` the points aren't rounded first, so a hull never shrinks below its points.
/// An error when a point isn't finite.
pub fn convex_hull(points: &[Vec2]) -> Result<Vec<Vec2>> {
    finite_points("convex_hull", points)?;
    let mut pts = points.to_vec();
    pts.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    pts.dedup();
    if pts.len() <= 2 {
        return Ok(pts);
    }
    let half = |seq: &mut dyn Iterator<Item = Vec2>| {
        let mut h: Vec<Vec2> = Vec::new();
        for p in seq {
            while let &[.., a, b] = h.as_slice() {
                if cross3(a, b, p) > 0.0 {
                    break;
                }
                h.pop();
            }
            h.push(p);
        }
        h.pop();
        h
    };
    let mut hull = half(&mut pts.iter().copied());
    hull.extend(half(&mut pts.iter().rev().copied()));
    Ok(hull)
}

/// The least distance between two convex polygons, 0 when they meet ([`convex_meet`]): `plan_distance` of
/// `seoul_roof_geom.py`.
#[must_use]
pub fn plan_distance(a: &[Vec2], b: &[Vec2]) -> f64 {
    if convex_meet(a, b) {
        return 0.0;
    }
    let ab = b.iter().map(|p| boundary_distance(a, *p)).fold(f64::INFINITY, f64::min);
    let ba = a.iter().map(|p| boundary_distance(b, *p)).fold(f64::INFINITY, f64::min);
    ab.min(ba)
}

/// The least distance between two upright prisms, each a convex plan polygon and a z range `(z0, z1)`
/// (`prism_distance` of `seoul_roof_geom.py`).
#[must_use]
pub fn prism_distance(a: (&[Vec2], f64, f64), b: (&[Vec2], f64, f64)) -> f64 {
    let dz = 0.0_f64.max(a.1 - b.2).max(b.1 - a.2);
    hypot(plan_distance(a.0, b.0), dz)
}

/// Whether the polygon, either winding, is convex within [`CONVEX_EPS`] (made counter-clockwise, then [`is_convex`]).
#[must_use]
pub fn is_convex_any(poly: &[Vec2]) -> bool {
    is_convex(&ccw(poly), CONVEX_EPS)
}
