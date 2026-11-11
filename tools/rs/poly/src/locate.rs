//! Points against polygons and segments: on a segment, inside a polygon (two semantics, both used), distances, and
//! whether two polygons meet.

use geom::Vec2;

use crate::eps::{ON_SEGMENT_EPS, SIDE_EPS};
use crate::polygon::sides;

/// Whether `p` lies on the segment `a`-`b` within `eps`: inside the segment's box grown by `eps`, and off its line by
/// at most `eps` times the segment's length (at least 1) as a cross product (`on_segment` of `seoul_landscape_geom.py`).
#[must_use]
pub fn on_segment(p: Vec2, a: Vec2, b: Vec2, eps: f64) -> bool {
    let in_box = a.x.min(b.x) - eps <= p.x
        && p.x <= a.x.max(b.x) + eps
        && a.y.min(b.y) - eps <= p.y
        && p.y <= a.y.max(b.y) + eps;
    in_box && (b - a).cross(p - a).abs() <= eps * (b - a).length().max(1.0)
}

/// Whether `p` lies inside the simple polygon (either winding, convex or not) or on its boundary within
/// [`ON_SEGMENT_EPS`]: a crossing count along the ray to +x (`in_poly` of `seoul_landscape_geom.py`). A side wholly
/// over or under `p` by more than twice the epsilon is neither touched nor crossed.
#[must_use]
pub fn in_poly(p: Vec2, poly: &[Vec2]) -> bool {
    let (above, under) = (p.y + 2.0 * ON_SEGMENT_EPS, p.y - 2.0 * ON_SEGMENT_EPS);
    let mut inside = false;
    for (a, b) in sides(poly) {
        if (a.y > above && b.y > above) || (a.y < under && b.y < under) {
            continue;
        }
        if on_segment(p, a, b, ON_SEGMENT_EPS) {
            return true;
        }
        if (a.y > p.y) != (b.y > p.y) && p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y) {
            inside = !inside;
        }
    }
    inside
}

/// Whether `p` lies inside the polygon by the plain crossing count along the ray to +x, the boundary falling either way
/// (`point_in_polygon` of `seoul_roof_geom.py`; [`polygon_distance`]'s sign, which is 0 on the boundary anyway).
#[must_use]
pub fn point_in_polygon(poly: &[Vec2], p: Vec2) -> bool {
    let mut inside = false;
    for (b, a) in sides(poly) {
        if (b.y > p.y) != (a.y > p.y) {
            let x = b.x + (p.y - b.y) * (a.x - b.x) / (a.y - b.y);
            if x > p.x {
                inside = !inside;
            }
        }
    }
    inside
}

/// The distance from `p` to the segment `a`-`b` (a point for a segment of no length).
#[must_use]
pub fn point_segment_distance(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let e = b - a;
    let ll = e.dot(e);
    let t = if ll > 0.0 {
        ((p - a).dot(e) / ll).clamp(0.0, 1.0)
    } else {
        0.0
    };
    (p - (a + e * t)).length()
}

/// The least distance from `p` to the polygon's boundary (`boundary_distance` of `seoul_roof_geom.py`); infinite for no
/// corners.
#[must_use]
pub fn boundary_distance(poly: &[Vec2], p: Vec2) -> f64 {
    sides(poly)
        .map(|(a, b)| point_segment_distance(p, a, b))
        .fold(f64::INFINITY, f64::min)
}

/// The least distance from `p` to the polygon's boundary, negative inside it (`polygon_distance` of
/// `seoul_roof_geom.py`).
#[must_use]
pub fn polygon_distance(poly: &[Vec2], p: Vec2) -> f64 {
    let d = boundary_distance(poly, p);
    if point_in_polygon(poly, p) { -d } else { d }
}

/// The distance from `p` to the polygon: 0 inside or on it ([`in_poly`]), else to its boundary (`dist_pt_poly` of
/// `seoul_landscape_geom.py`).
#[must_use]
pub fn dist_pt_poly(p: Vec2, poly: &[Vec2]) -> f64 {
    if in_poly(p, poly) {
        0.0
    } else {
        boundary_distance(poly, p)
    }
}

/// The side of `r` from the line `p`-`q`: 1 left, -1 right, 0 within [`SIDE_EPS`] as a cross product.
fn side(p: Vec2, q: Vec2, r: Vec2) -> i8 {
    let v = (q - p).cross(r - p);
    if v.abs() <= SIDE_EPS {
        0
    } else if v > 0.0 {
        1
    } else {
        -1
    }
}

/// Whether the segments `a`-`b` and `c`-`d` touch or cross (`segments_meet` of `seoul_landscape_geom.py`).
#[must_use]
pub fn segments_meet(a: Vec2, b: Vec2, c: Vec2, d: Vec2) -> bool {
    let (s1, s2, s3, s4) = (side(a, b, c), side(a, b, d), side(c, d, a), side(c, d, b));
    if s1 != s2 && s3 != s4 && ![s1, s2, s3, s4].contains(&0) {
        return true;
    }
    on_segment(c, a, b, ON_SEGMENT_EPS)
        || on_segment(d, a, b, ON_SEGMENT_EPS)
        || on_segment(a, c, d, ON_SEGMENT_EPS)
        || on_segment(b, c, d, ON_SEGMENT_EPS)
}

/// Whether two simple polygons touch or overlap: some sides meet, or one holds the other's first corner
/// (`polys_meet` of `seoul_landscape_geom.py`). False when either has no corners.
#[must_use]
pub fn polys_meet(a: &[Vec2], b: &[Vec2]) -> bool {
    if sides(a).any(|(p, q)| sides(b).any(|(r, s)| segments_meet(p, q, r, s))) {
        return true;
    }
    match (a.first(), b.first()) {
        (Some(&pa), Some(&pb)) => in_poly(pa, b) || in_poly(pb, a),
        _ => false,
    }
}

/// The least distance between two simple polygons, convex or not, 0 where they meet (`dist_poly_poly` of
/// `seoul_landscape_geom.py`).
#[must_use]
pub fn dist_poly_poly(a: &[Vec2], b: &[Vec2]) -> f64 {
    if polys_meet(a, b) {
        return 0.0;
    }
    let ab = a.iter().map(|p| dist_pt_poly(*p, b)).fold(f64::INFINITY, f64::min);
    let ba = b.iter().map(|q| dist_pt_poly(*q, a)).fold(f64::INFINITY, f64::min);
    ab.min(ba)
}
