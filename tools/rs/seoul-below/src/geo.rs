//! The plan geometry the placement reads, ported by name from `seoul_below_base.py` (`dirv`, `add`, `at`,
//! `rect_poly`, `heading`, `seg_poly`, `ngon`, `project`, `sat_depth`, `grow`) and `seoul_below_clear.py` (`clear`,
//! `point_in`, `inside`), with CPython's bits through `geom::pymath`. Angles are plan degrees; points are plan studs.

use geom::Vec2;
use geom::pymath::{degrees, dist, radians};

/// A plan point.
pub type P = (f64, f64);

/// `seoul_below_clear.TOL`.
const TOL: f64 = 1e-6;
/// `clear`'s least overlap depth that counts (`sat_depth(poly, q) > 1e-3`).
const CLEAR_DEPTH: f64 = 1e-3;
/// `sat_depth`'s shortest edge it takes a normal of.
const EDGE_MIN: f64 = 1e-12;
/// A quarter turn, degrees.
const QUARTER: f64 = 90.0;
/// A full turn, degrees.
const TURN: f64 = 360.0;
/// Half.
const HALF: f64 = 0.5;

/// `dirv(deg)`.
#[must_use]
pub fn dirv(deg: f64) -> P {
    let a = radians(deg);
    (a.cos(), a.sin())
}

/// `add(p, q, k)`.
#[must_use]
pub fn add(p: P, q: P, k: f64) -> P {
    (p.0 + k * q.0, p.1 + k * q.1)
}

/// `at(c, yaw, u, v)`: the point (u, v) of a frame at c turned by yaw.
#[must_use]
pub fn at(c: P, yaw: f64, u: f64, v: f64) -> P {
    let (d, n) = (dirv(yaw), dirv(yaw + QUARTER));
    (c.0 + u * d.0 + v * n.0, c.1 + u * d.1 + v * n.1)
}

/// `rect_poly(c, yaw, w, d)`: counter-clockwise from (-w/2, -d/2).
#[must_use]
pub fn rect_poly(c: P, yaw: f64, w: f64, d: f64) -> Vec<P> {
    [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]
        .iter()
        .map(|&(su, sv)| at(c, yaw, su * w / 2.0, sv * d / 2.0))
        .collect()
}

/// `heading(a, b)`.
#[must_use]
pub fn heading(a: P, b: P) -> f64 {
    degrees((b.1 - a.1).atan2(b.0 - a.0))
}

/// `math.dist(a, b)`.
#[must_use]
pub fn distance(a: P, b: P) -> f64 {
    dist(Vec2::new(a.0, a.1), Vec2::new(b.0, b.1))
}

/// `seg_poly(a, b, width)`.
#[must_use]
pub fn seg_poly(a: P, b: P, width: f64) -> Vec<P> {
    rect_poly(
        ((a.0 + b.0) / 2.0, (a.1 + b.1) / 2.0),
        heading(a, b),
        distance(a, b),
        width,
    )
}

/// `ngon(c, r_vertex, sides, start)`.
#[must_use]
pub fn ngon(c: P, r_vertex: f64, sides: u32, start: f64) -> Vec<P> {
    (0..sides)
        .map(|k| add(c, dirv(start + TURN * f64::from(k) / f64::from(sides)), r_vertex))
        .collect()
}

/// `project(p, a, yaw)`: (s along yaw from a, t to its left).
#[must_use]
pub fn project(p: P, a: P, yaw: f64) -> P {
    let (d, n) = (dirv(yaw), dirv(yaw + QUARTER));
    let q = (p.0 - a.0, p.1 - a.1);
    (q.0 * d.0 + q.1 * d.1, q.0 * n.0 + q.1 * n.1)
}

/// `sat_depth(P, Q)`: the least overlap depth of two convex polygons along their edge normals (<= 0 apart or
/// touching).
#[must_use]
pub fn sat_depth(a: &[P], b: &[P]) -> f64 {
    let mut best = f64::INFINITY;
    for poly in [a, b] {
        for i in 0..poly.len() {
            let (p, q) = (poly[i], poly[(i + 1) % poly.len()]);
            let e = (q.0 - p.0, q.1 - p.1);
            let n = geom::pymath::hypot(e.0, e.1);
            if n < EDGE_MIN {
                continue;
            }
            let n = (-e.1 / n, e.0 / n);
            let span = |s: &[P]| {
                let t: Vec<f64> = s.iter().map(|p| p.0 * n.0 + p.1 * n.1).collect();
                (
                    t.iter().copied().fold(f64::INFINITY, f64::min),
                    t.iter().copied().fold(f64::NEG_INFINITY, f64::max),
                )
            };
            let ((lo_a, hi_a), (lo_b, hi_b)) = (span(a), span(b));
            best = best.min(hi_a.min(hi_b) - lo_a.max(lo_b));
        }
    }
    best
}

/// `grow(poly, k)`: a convex polygon's outward offset by k (k < 0 shrinks it).
#[must_use]
pub fn grow(poly: &[P], k: f64) -> Vec<P> {
    let n = poly.len();
    let area: f64 = (0..n)
        .map(|i| poly[i].0 * poly[(i + 1) % n].1 - poly[(i + 1) % n].0 * poly[i].1)
        .sum();
    let sgn = if area > 0.0 { 1.0 } else { -1.0 };
    let lines: Vec<(P, P)> = (0..n)
        .map(|i| {
            let (a, b) = (poly[i], poly[(i + 1) % n]);
            let l = distance(a, b);
            let (nx, ny) = (sgn * (b.1 - a.1) / l, -sgn * (b.0 - a.0) / l);
            ((a.0 + nx * k, a.1 + ny * k), (b.0 - a.0, b.1 - a.1))
        })
        .collect();
    (0..n)
        .map(|i| {
            let ((p, d), (q, e)) = (lines[(i + n - 1) % n], lines[i]);
            let den = d.0 * e.1 - d.1 * e.0;
            let t = ((q.0 - p.0) * e.1 - (q.1 - p.1) * e.0) / den;
            (p.0 + t * d.0, p.1 + t * d.1)
        })
        .collect()
}

/// A polygon's plan box (x0, y0, x1, y1).
#[must_use]
pub fn bbox(poly: &[P]) -> [f64; 4] {
    poly.iter().fold(
        [f64::INFINITY, f64::INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY],
        |b, p| [b[0].min(p.0), b[1].min(p.1), b[2].max(p.0), b[3].max(p.1)],
    )
}

/// A named block: what a placement keeps clear of (`blocks`' `(name, poly)`).
#[derive(Clone, Debug, PartialEq)]
pub struct Blocker {
    /// Its name.
    pub name: String,
    /// Its convex outline.
    pub poly: Vec<P>,
}

/// `clear(poly, blks)`: the names of the blocks poly overlaps (empty when clear), boxes first.
#[must_use]
pub fn clear(poly: &[P], blks: &[Blocker]) -> Vec<String> {
    let a = bbox(poly);
    blks.iter()
        .filter(|blk| {
            let b = bbox(&blk.poly);
            !(a[0] >= b[2] || b[0] >= a[2] || a[1] >= b[3] || b[1] >= a[3]) && sat_depth(poly, &blk.poly) > CLEAR_DEPTH
        })
        .map(|blk| blk.name.clone())
        .collect()
}

/// `point_in(poly, p)`: whether p lies inside a simple polygon, by the crossings of a ray to +x.
#[must_use]
pub fn point_in(poly: &[P], p: P) -> bool {
    let n = poly.len();
    let mut inside = false;
    for i in 0..n {
        let (a, b) = (poly[i], poly[(i + 1) % n]);
        if (a.1 > p.1) != (b.1 > p.1) && p.0 < a.0 + (p.1 - a.1) * (b.0 - a.0) / (b.1 - a.1) {
            inside = !inside;
        }
    }
    inside
}

/// `_cross(a, b, c)`.
fn cross(a: P, b: P, c: P) -> f64 {
    (b.0 - a.0) * (c.1 - a.1) - (b.1 - a.1) * (c.0 - a.0)
}

/// `_edges_cross(P, Q)`: whether an edge of one properly crosses an edge of the other.
fn edges_cross(a: &[P], b: &[P]) -> bool {
    let (na, nb) = (a.len(), b.len());
    (0..na).any(|i| {
        let (p, q) = (a[i], a[(i + 1) % na]);
        (0..nb).any(|j| {
            let (c, d) = (b[j], b[(j + 1) % nb]);
            cross(p, q, c) * cross(p, q, d) < -TOL && cross(c, d, p) * cross(c, d, q) < -TOL
        })
    })
}

/// `inside(poly, outer)`: whether every point of poly lies inside the simple polygon outer and no edges cross.
#[must_use]
pub fn inside(poly: &[P], outer: &[P]) -> bool {
    poly.iter().all(|&q| point_in(outer, q)) && !edges_cross(poly, outer)
}

/// The middle of two points.
#[must_use]
pub fn mid(a: P, b: P) -> P {
    ((a.0 + b.0) * HALF, (a.1 + b.1) * HALF)
}

/// `_seg_dist(p, a, b)`: the distance from p to the segment a-b.
#[must_use]
pub fn seg_dist(p: P, a: P, b: P) -> f64 {
    let d = (b.0 - a.0, b.1 - a.1);
    let n = d.0 * d.0 + d.1 * d.1;
    let k = if n < TOL {
        0.0
    } else {
        (((p.0 - a.0) * d.0 + (p.1 - a.1) * d.1) / n).clamp(0.0, 1.0)
    };
    distance(p, (a.0 + k * d.0, a.1 + k * d.1))
}

/// The plan gap between two convex polygons: 0 when they overlap or touch, else the least vertex-to-side distance.
#[must_use]
pub fn gap(a: &[P], b: &[P]) -> f64 {
    if sat_depth(a, b) >= 0.0 {
        return 0.0;
    }
    let one_way = |p: &[P], q: &[P]| {
        p.iter()
            .flat_map(|&v| (0..q.len()).map(move |j| (v, j)))
            .map(|(v, j)| seg_dist(v, q[j], q[(j + 1) % q.len()]))
            .fold(f64::INFINITY, f64::min)
    };
    one_way(a, b).min(one_way(b, a))
}
