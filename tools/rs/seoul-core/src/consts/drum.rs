//! The stadium drum's plan geometry other sections read, under the Python's names:
//! - `studio/context/seoul_stadium_drum.py`'s facet constants and plane helpers (s2's drum geometry), archive metres
//!   and degrees;
//! - the drum's plan lines as the towers and the forks meet them, and the plane helpers over them
//!   (`studio/context/seoul_towers_drum_line.py`, s4: [`drum_ring`], [`outer_line`], [`angle_of`], [`archive_dir`],
//!   [`ray_hits`], [`clearance`], [`offset`]), plan studs and plan degrees about the root, each with the Python's
//!   operation order.

use geom::Vec2;
use geom::pymath::{degrees, hypot, radians};

use crate::consts::source::{PyDatum, PyValue};
use crate::consts::stadium::{GALLERIES, GLAZING_R, GLAZING_T, RING_FACETS, RING_PHASE, outer_apothem};
use crate::error::{Result, SeoulError};
use crate::frames::Frames;

/// Degrees in a turn (`FULL_TURN`).
/// Python: `seoul_stadium_drum.py:185`.
pub const FULL_TURN: f64 = 360.0;
/// The halving of a facet and of the glazing's thickness.
const HALF: f64 = 2.0;
/// The arch's first gallery (`ARCH_FROM = dims.GALLERIES[2][0]`, GalleryC): the arch springs from its joint.
/// Python: `seoul_stadium_drum.py:122`.
pub const ARCH_FROM: &str = GALLERIES[2].key;
/// The arch's second gallery (`ARCH_TO = dims.GALLERIES[1][0]`, GalleryB).
/// Python: `seoul_stadium_drum.py:123`.
pub const ARCH_TO: &str = GALLERIES[1].key;

/// `FACET_DEG = 360.0 / dims.RING_FACETS`.
#[must_use]
pub fn facet_deg() -> f64 {
    // RING_FACETS is a small count, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let facets = RING_FACETS as f64;
    FULL_TURN / facets
}

/// `HALF_FACET = math.radians(FACET_DEG / 2)`, radians.
#[must_use]
pub fn half_facet() -> f64 {
    radians(facet_deg() / HALF)
}

/// `R_OUT = dims.GLAZING_R + dims.GLAZING_T / 2`: the glazing's outer face (a vertex radius).
#[must_use]
pub fn r_out() -> f64 {
    GLAZING_R + GLAZING_T / HALF
}

/// `PLINTH_APOTHEM = dims.outer_apothem()`: the plinth's outer face.
#[must_use]
pub fn plinth_apothem() -> f64 {
    outer_apothem()
}

/// `theta(k)`: facet k's first bay line, `dims.RING_PHASE + k * FACET_DEG`.
#[must_use]
pub fn theta(k: usize) -> f64 {
    // k is a facet index under RING_FACETS, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let k = k as f64;
    RING_PHASE + k * facet_deg()
}

/// `polar(r, deg)`: `(r cos a, r sin a)` with `a = math.radians(deg)`.
#[must_use]
pub fn polar(r: f64, deg: f64) -> (f64, f64) {
    let a = radians(deg);
    (r * a.cos(), r * a.sin())
}

// --- the drum's plan lines as other sections meet them (`seoul_towers_drum_line.py`, s4), plan studs; angles plan
// degrees about the root

/// The towers' drum line module.
pub const DRUM_LINE_PY: &str = "studio/context/seoul_towers_drum_line.py";
/// `PARALLEL`: a ray and an edge whose cross product is under this are parallel (no crossing).
/// Python: `seoul_towers_drum_line.py:45`.
pub const PARALLEL: f64 = 1e-12;
/// `COLLINEAR`: two edges' unit directions whose cross product is under this lie on one line (offset).
/// Python: `seoul_towers_drum_line.py:46`.
pub const COLLINEAR: f64 = 1e-9;

/// `drum_ring(ctx, vertex_r_m)`: the drum's `RING_FACETS`-gon on `RING_PHASE` at vertex radius `vertex_r_m`, CCW.
#[must_use]
pub fn drum_ring(ctx: &Frames, vertex_r_m: f64) -> Vec<Vec2> {
    (0..RING_FACETS)
        .map(|k| {
            let (x, y) = polar(vertex_r_m, theta(k));
            ctx.xy(x, y)
        })
        .collect()
}

/// `outer_line(ctx)`: [`drum_ring`] at the plinth's outer face's vertex radius.
#[must_use]
pub fn outer_line(ctx: &Frames) -> Vec<Vec2> {
    drum_ring(ctx, plinth_apothem() / half_facet().cos())
}

/// `angle_of(ctx, p)`: plan degrees of `p` about the root.
#[must_use]
pub fn angle_of(ctx: &Frames, p: Vec2) -> f64 {
    degrees((p.y - ctx.root.y).atan2(p.x - ctx.root.x))
}

/// `archive_dir(ctx, deg)`: the plan direction of the archive angle `deg` about the drum's centre.
#[must_use]
pub fn archive_dir(ctx: &Frames, deg: f64) -> f64 {
    let (x, y) = polar(1.0, deg);
    angle_of(ctx, ctx.xy(x, y))
}

/// `ray_hits(poly, origin, deg)`: where the ray from `origin` at plan `deg` enters and leaves a convex CCW polygon,
/// as distances along the ray (the entry clamped to 0), or None when it misses.
#[must_use]
pub fn ray_hits(poly: &[Vec2], origin: Vec2, deg: f64) -> Option<(f64, f64)> {
    let r = radians(deg);
    let d = Vec2::new(r.cos(), r.sin());
    let (mut lo, mut hi) = (f64::NEG_INFINITY, f64::INFINITY);
    let n = poly.len();
    for k in 0..n {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        let e = Vec2::new(b.x - a.x, b.y - a.y);
        let c0 = e.x * (origin.y - a.y) - e.y * (origin.x - a.x);
        let c1 = e.x * d.y - e.y * d.x;
        if c1.abs() < PARALLEL {
            if c0 < 0.0 {
                return None;
            }
            continue;
        }
        let s = -c0 / c1;
        if c1 > 0.0 {
            lo = py_max(lo, s);
        } else {
            hi = py_min(hi, s);
        }
    }
    if lo > hi || hi < 0.0 {
        return None;
    }
    Some((py_max(lo, 0.0), hi))
}

/// Python's `max(a, b)` of two floats: `b` only when it is greater.
#[must_use]
pub fn py_max(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// Python's `min(a, b)` of two floats: `b` only when it is less.
#[must_use]
pub fn py_min(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// `_seg_dist(p, a, b)`: the distance from `p` to the segment `a -> b`.
fn seg_dist(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let (ex, ey) = (b.x - a.x, b.y - a.y);
    let ll = ex * ex + ey * ey;
    let t = if ll <= 0.0 {
        0.0
    } else {
        py_max(0.0, py_min(1.0, ((p.x - a.x) * ex + (p.y - a.y) * ey) / ll))
    };
    hypot(p.x - a.x - t * ex, p.y - a.y - t * ey)
}

/// `_separated(a, b)`: a separating axis among `a`'s edge normals (`b` wholly outside one of `a`'s edges).
fn separated(a: &[Vec2], b: &[Vec2]) -> bool {
    let n = a.len();
    (0..n).any(|k| {
        let (p, q) = (a[k], a[(k + 1) % n]);
        let (ex, ey) = (q.x - p.x, q.y - p.y);
        b.iter().all(|v| ex * (v.y - p.y) - ey * (v.x - p.x) < 0.0)
    })
}

/// `clearance(a, b)`: the least distance between two convex CCW polygons, 0 when they overlap or touch.
#[must_use]
pub fn clearance(a: &[Vec2], b: &[Vec2]) -> f64 {
    if !(separated(a, b) || separated(b, a)) {
        return 0.0;
    }
    let mut best = f64::INFINITY;
    for (poly, other) in [(a, b), (b, a)] {
        let n = other.len();
        for &p in poly {
            for k in 0..n {
                best = py_min(best, seg_dist(p, other[k], other[(k + 1) % n]));
            }
        }
    }
    best
}

/// `offset(poly, d)`: a convex CCW polygon's edges moved `d` outward, meeting at their new corners (mitred), one
/// point per vertex; a vertex whose two edges lie on one line moves `d` along their normal. An error for a zero-length
/// edge or an outline that doubles back.
pub fn offset(poly: &[Vec2], d: f64) -> Result<Vec<Vec2>> {
    let n = poly.len();
    let mut lines = Vec::with_capacity(n);
    for k in 0..n {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        let ln = hypot(b.x - a.x, b.y - a.y);
        if ln == 0.0 {
            return Err(SeoulError::Outline {
                reason: format!(
                    "seoul_towers_drum_line.offset: vertices {k} and {} repeat the point {a:?}",
                    (k + 1) % n
                ),
            });
        }
        let t = Vec2::new((b.x - a.x) / ln, (b.y - a.y) / ln);
        let out = Vec2::new(t.y, -t.x);
        lines.push((Vec2::new(a.x + out.x * d, a.y + out.y * d), t));
    }
    let mut pts = Vec::with_capacity(n);
    for k in 0..n {
        let (p, t) = lines[(k + n - 1) % n];
        let (q, u) = lines[k];
        let turn = t.x * u.y - t.y * u.x;
        if turn.abs() < COLLINEAR {
            if t.x * u.x + t.y * u.y < 0.0 {
                return Err(SeoulError::Outline {
                    reason: format!(
                        "seoul_towers_drum_line.offset: the outline doubles back at vertex {k} {:?}",
                        poly[k]
                    ),
                });
            }
            pts.push(q);
            continue;
        }
        let s = ((q.x - p.x) * u.y - (q.y - p.y) * u.x) / turn;
        pts.push(Vec2::new(p.x + s * t.x, p.y + s * t.y));
    }
    Ok(pts)
}

const fn line_datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: DRUM_LINE_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of the drum line's constants and functions with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    line_datum("PARALLEL", 45, PyValue::Float(PARALLEL)),
    line_datum("COLLINEAR", 46, PyValue::Float(COLLINEAR)),
    line_datum("drum_ring", 54, PyValue::Function),
    line_datum("outer_line", 62, PyValue::Function),
    line_datum("angle_of", 79, PyValue::Function),
    line_datum("archive_dir", 83, PyValue::Function),
    line_datum("ray_hits", 88, PyValue::Function),
    line_datum("clearance", 131, PyValue::Function),
    line_datum("offset", 173, PyValue::Function),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn python_values() {
        // python3 -I -c 'import math; print(repr(math.radians(3.0 / 2)), repr(74.6 + 0.42 / 2))'
        assert_eq!(facet_deg(), 3.0);
        assert_eq!(half_facet(), 0.026_179_938_779_914_945);
        assert_eq!(r_out(), 74.809_999_999_999_99);
        assert_eq!(theta(2), 6.0);
        assert_eq!(ARCH_FROM, "GalleryC");
        assert_eq!(ARCH_TO, "GalleryB");
    }

    fn square() -> Vec<Vec2> {
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(2.0, 0.0),
            Vec2::new(2.0, 2.0),
            Vec2::new(0.0, 2.0),
        ]
    }

    #[test]
    fn a_ray_through_a_square() {
        let hits = ray_hits(&square(), Vec2::new(-1.0, 1.0), 0.0);
        assert_eq!(hits, Some((1.0, 3.0)));
        assert_eq!(ray_hits(&square(), Vec2::new(-1.0, 3.0), 0.0), None);
        assert_eq!(ray_hits(&square(), Vec2::new(1.0, 1.0), 0.0), Some((0.0, 1.0)));
    }

    #[test]
    fn clearance_and_offset() {
        let a = square();
        let b: Vec<Vec2> = a.iter().map(|p| Vec2::new(p.x + 5.0, p.y)).collect();
        assert_eq!(clearance(&a, &b), 3.0);
        let c: Vec<Vec2> = a.iter().map(|p| Vec2::new(p.x + 1.0, p.y)).collect();
        assert_eq!(clearance(&a, &c), 0.0);
        let grown = offset(&a, 1.0).unwrap();
        assert_eq!(grown[0], Vec2::new(-1.0, -1.0));
        assert_eq!(grown[2], Vec2::new(3.0, 3.0));
        let repeated = vec![a[0], a[0], a[2]];
        assert!(offset(&repeated, 1.0).is_err());
    }
}
