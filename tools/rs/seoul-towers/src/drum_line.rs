//! The stadium drum's plan lines as the towers meet them, and the plane helpers placement and the joint use
//! (`studio/context/seoul_towers_drum_line.py`, s4; answers 88, 89 and 91): the subset these nodes read, each under
//! its Python name with the Python's operation order. Plan studs; angles plan degrees about the root.

use std::cmp::Ordering;

use geom::Vec2;
use geom::pymath::{degrees, hypot, radians};
use seoul_core::consts::drum::{half_facet, plinth_apothem, polar, r_out, theta};
use seoul_core::consts::stadium::RING_FACETS;
use seoul_core::frames::Frames;

use crate::error::{Result, TowersError};

/// `FULL_TURN`.
/// Python: `seoul_towers_drum_line.py:43`.
pub const FULL_TURN: f64 = 360.0;
/// `HALF_TURN`.
/// Python: `seoul_towers_drum_line.py:43`.
pub const HALF_TURN: f64 = 180.0;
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

/// `seam_line(ctx)`: [`drum_ring`] at the glazing's outer face (`R_OUT`), the joint's seam.
#[must_use]
pub fn seam_line(ctx: &Frames) -> Vec<Vec2> {
    drum_ring(ctx, r_out())
}

/// `wrap(deg)`: an angle in (-180, 180] (`math.fmod`, then one turn either way).
#[must_use]
pub fn wrap(deg: f64) -> f64 {
    let a = deg % FULL_TURN;
    if a <= -HALF_TURN {
        a + FULL_TURN
    } else if a > HALF_TURN {
        a - FULL_TURN
    } else {
        a
    }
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

/// Python's `max(a, b)`: `b` only when it is greater.
pub(crate) fn py_max(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// Python's `min(a, b)`: `b` only when it is less.
pub(crate) fn py_min(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// Python's ordering of two floats in a sort: less, greater, else equal.
pub(crate) fn py_cmp(a: f64, b: f64) -> Ordering {
    if a < b {
        Ordering::Less
    } else if a > b {
        Ordering::Greater
    } else {
        Ordering::Equal
    }
}

/// Python's ordering of `(f, (x, y))` tuples.
pub(crate) fn py_cmp_keyed(a: (f64, Vec2), b: (f64, Vec2)) -> Ordering {
    py_cmp(a.0, b.0)
        .then_with(|| py_cmp(a.1.x, b.1.x))
        .then_with(|| py_cmp(a.1.y, b.1.y))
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
            return Err(TowersError::value(format!(
                "seoul_towers_drum_line.offset: vertices {k} and {} repeat the point {a:?}",
                (k + 1) % n
            )));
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
                return Err(TowersError::value(format!(
                    "seoul_towers_drum_line.offset: the outline doubles back at vertex {k} {:?}",
                    poly[k]
                )));
            }
            pts.push(q);
            continue;
        }
        let s = ((q.x - p.x) * u.y - (q.y - p.y) * u.x) / turn;
        pts.push(Vec2::new(p.x + s * t.x, p.y + s * t.y));
    }
    Ok(pts)
}

/// `between(ctx, poly, p, q)`: `poly`'s vertices whose angle about the root lies strictly between `p`'s and `q`'s
/// (the shorter way), from `p` to `q`.
#[must_use]
pub fn between(ctx: &Frames, poly: &[Vec2], p: Vec2, q: Vec2) -> Vec<Vec2> {
    let (a, b) = (angle_of(ctx, p), angle_of(ctx, q));
    let span = wrap(b - a);
    let mut picked: Vec<(f64, Vec2)> = poly.iter().map(|&v| (wrap(angle_of(ctx, v) - a) / span, v)).collect();
    picked.sort_by(|x, y| py_cmp_keyed(*x, *y));
    picked
        .into_iter()
        .filter(|(f, _)| 0.0 < *f && *f < 1.0)
        .map(|(_, v)| v)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square() -> Vec<Vec2> {
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(2.0, 0.0),
            Vec2::new(2.0, 2.0),
            Vec2::new(0.0, 2.0),
        ]
    }

    #[test]
    fn wrap_keeps_minus_half_out() {
        assert_eq!(wrap(-180.0), 180.0);
        assert_eq!(wrap(540.0), 180.0);
        assert_eq!(wrap(-190.0), 170.0);
        assert_eq!(wrap(190.0), -170.0);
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

    #[test]
    fn between_runs_the_short_way() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 1.0,
            fall_z: 0.0,
        };
        let ring = drum_ring(&ctx, 10.0);
        let p = Vec2::new(10.0, -0.5);
        let q = Vec2::new(10.0, 1.0);
        let got = between(&ctx, &ring, p, q);
        // p and q at plan -2.9 and 5.7 degrees: of the ring's vertices (plan angle = archive angle - 90, a vertex
        // every 3 degrees) those at plan 0 and 3 lie between
        assert_eq!(got.len(), 2);
        assert!(angle_of(&ctx, got[0]) < angle_of(&ctx, got[1]));
    }
}
