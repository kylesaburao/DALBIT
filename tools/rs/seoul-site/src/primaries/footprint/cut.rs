//! The footprint cut outside the drum's outer line (`seoul_towers_drum_line.cut_outside`,
//! `seoul_towers_drum_line.py:263`, with `inside`, `segment_inside` and `_at`): the polygon's boundary from its first
//! vertex outside the line, each run inside it replaced by the line's vertices between the crossings (the shorter
//! way round the root, seoul-towers' `between`). The line is convex and counter-clockwise.

use geom::Vec2;
use seoul_core::consts::drum::{PARALLEL, py_max, py_min};
use seoul_core::frames::Frames;
use seoul_towers::drum_line::between;

use crate::error::SiteError;
use crate::primaries::footprint::outline_error;

/// `inside(poly, p)`: `p` strictly inside the convex CCW polygon.
pub fn inside(poly: &[Vec2], p: Vec2) -> bool {
    let n = poly.len();
    (0..n).all(|k| {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) > 0.0
    })
}

/// `segment_inside(a, b, poly)`: the parameters `(t0, t1)` of the run of `a -> b` inside the convex CCW polygon, or
/// `None` when it misses.
fn segment_inside(a: Vec2, b: Vec2, poly: &[Vec2]) -> Option<(f64, f64)> {
    let (mut t0, mut t1) = (0.0, 1.0);
    let d = Vec2::new(b.x - a.x, b.y - a.y);
    let n = poly.len();
    for k in 0..n {
        let (q, r) = (poly[k], poly[(k + 1) % n]);
        let e = Vec2::new(r.x - q.x, r.y - q.y);
        let f0 = e.x * (a.y - q.y) - e.y * (a.x - q.x);
        let df = e.x * d.y - e.y * d.x;
        if df.abs() < PARALLEL {
            if f0 <= 0.0 {
                return None;
            }
            continue;
        }
        let t = -f0 / df;
        if df > 0.0 {
            t0 = py_max(t0, t);
        } else {
            t1 = py_min(t1, t);
        }
    }
    (t0 < t1).then_some((t0, t1))
}

/// `_at(a, b, t)`.
fn at(a: Vec2, b: Vec2, t: f64) -> Vec2 {
    Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}

/// `cut_outside(ctx, poly, other)` (module doc); the Python's two failures as errors.
pub fn cut_outside(ctx: &Frames, poly: &[Vec2], other: &[Vec2]) -> Result<Vec<Vec2>, SiteError> {
    let n = poly.len();
    let start = (0..n).find(|&k| !inside(other, poly[k])).ok_or_else(|| {
        outline_error("seoul_towers_drum_line: cut_outside: every vertex is inside the other polygon")
    })?;
    let ring: Vec<Vec2> = poly[start..].iter().chain(&poly[..start]).copied().collect();
    let mut out = Vec::new();
    let mut entered: Option<Vec2> = None;
    for k in 0..n {
        let (a, b) = (ring[k], ring[(k + 1) % n]);
        if entered.is_none() {
            out.push(a);
        }
        let Some((s0, s1)) = segment_inside(a, b, other) else {
            continue;
        };
        if s0 > 0.0 && entered.is_none() {
            let p = at(a, b, s0);
            entered = Some(p);
            out.push(p);
        }
        if s1 < 1.0
            && let Some(from) = entered.take()
        {
            let leave = at(a, b, s1);
            out.extend(between(ctx, other, from, leave));
            out.push(leave);
        }
    }
    if entered.is_some() {
        return Err(outline_error(
            "seoul_towers_drum_line: cut_outside: the boundary enters the other polygon and never leaves",
        ));
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn frames() -> Frames {
        Frames {
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 1.0,
            fall_z: 0.0,
        }
    }

    fn square(c: Vec2, h: f64) -> Vec<Vec2> {
        vec![
            Vec2::new(c.x - h, c.y - h),
            Vec2::new(c.x + h, c.y - h),
            Vec2::new(c.x + h, c.y + h),
            Vec2::new(c.x - h, c.y + h),
        ]
    }

    #[test]
    fn a_square_over_the_line_loses_its_corner_inside() {
        let ctx = frames();
        let line = square(Vec2::ZERO, 10.0);
        let got = cut_outside(&ctx, &square(Vec2::new(10.0, 10.0), 5.0), &line).unwrap();
        // the corner (5, 5) is inside: the boundary enters the line at (5, 10), follows it round its corner (10, 10)
        // and leaves at (10, 5)
        assert!(got.iter().all(|&p| !inside(&line, p)), "{got:?}");
        assert_eq!(
            got,
            vec![
                Vec2::new(15.0, 5.0),
                Vec2::new(15.0, 15.0),
                Vec2::new(5.0, 15.0),
                Vec2::new(5.0, 10.0),
                Vec2::new(10.0, 10.0),
                Vec2::new(10.0, 5.0)
            ]
        );
    }

    #[test]
    fn a_polygon_wholly_inside_is_an_error() {
        let ctx = frames();
        assert!(cut_outside(&ctx, &square(Vec2::ZERO, 1.0), &square(Vec2::ZERO, 10.0)).is_err());
    }
}
