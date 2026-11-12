//! Plan helpers ported literally from the Python they name, so float results and ties match: Python's `max(a, b)` and
//! `min(a, b)` keep the first argument on a tie, and `min(1, max(0, t))` clamps that way.

use geom::Vec2;
use geom::pymath::dist;

use crate::error::{Result, TowerKitError};

/// `seoul_towerkit_face.py:115` `EPS`: float noise in plan geometry, far below the smallest part side.
pub const EPS: f64 = 1e-6;
/// The divisor that halves (the Python's `/ 2`: a width to a half width, a sum to a mean).
pub const HALVES: f64 = 2.0;
/// A segment's middle share (`_along(a, b, 0.5)`).
pub const MIDDLE: f64 = 0.5;

/// Python's `max(a, b)`: `a` unless `b` is greater.
#[must_use]
pub fn py_max(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// Python's `min(a, b)`: `a` unless `b` is less.
#[must_use]
pub fn py_min(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// Python's `min(1.0, max(0.0, t))`.
#[must_use]
pub fn clamp01(t: f64) -> f64 {
    py_min(1.0, py_max(0.0, t))
}

/// `_along(a, b, t)`: `a + (b - a) * t`.
#[must_use]
pub fn along(a: Vec2, b: Vec2, t: f64) -> Vec2 {
    Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}

/// `_unit(d)`: `d` over its length (`seoul_towerkit_face._unit`, `seoul_towerkit_form._unit`).
pub fn unit(d: Vec2, what: &'static str) -> Result<Vec2> {
    let n = d.length();
    if n == 0.0 || !n.is_finite() {
        return Err(TowerKitError::ZeroLength { what });
    }
    Ok(Vec2::new(d.x / n, d.y / n))
}

/// `seoul_towerkit_form.edge_normal(a, b)`: the outward unit normal of a CCW outline's edge `a -> b`.
pub fn edge_normal(a: Vec2, b: Vec2) -> Result<Vec2> {
    unit(Vec2::new(b.y - a.y, a.x - b.x), "edge_normal")
}

/// `seoul_towerkit_form.signed_area`: positive for a counter-clockwise outline.
#[must_use]
pub fn signed_area(points: &[Vec2]) -> f64 {
    let n = points.len();
    let mut sum = 0.0;
    for i in 0..n {
        let (p, q) = (points[i], points[(i + 1) % n]);
        sum += p.x * q.y - q.x * p.y;
    }
    sum / HALVES
}

/// An outline's edges `(points[i], points[i + 1])`, wrapping (`_edges`).
pub fn edges(outline: &[Vec2]) -> impl Iterator<Item = (Vec2, Vec2)> + '_ {
    let n = outline.len();
    (0..n).map(move |i| (outline[i], outline[(i + 1) % n]))
}

/// The point before index `i` round a ring (Python's `seq[i - 1]`).
#[must_use]
pub fn before<T: Copy>(ring: &[T], i: usize) -> T {
    ring[(i + ring.len() - 1) % ring.len()]
}

/// `seoul_towerkit_face._seg_dist`: the distance from `p` to the segment `a`-`b`.
#[must_use]
pub fn seg_dist(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let d = b - a;
    let n2 = d.dot(d);
    let t = if n2 == 0.0 { 0.0 } else { clamp01((p - a).dot(d) / n2) };
    dist(p, along(a, b, t))
}
