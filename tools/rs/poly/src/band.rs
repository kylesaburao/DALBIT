//! A polygon against a band or an upright line (`seoul_landscape_geom.py`): its extent within a band ([`band_xrange`],
//! [`band_overlap_xrange`], [`band_yrange`]), where an upright line meets its upper or lower side ([`edge_hit`]), the
//! runs along its lower side ([`lower_spans`]) and a point moved into the nearest of some spans ([`nearest_in`]).

use std::cmp::Ordering;

use geom::Vec2;
use geom::pymath::hypot;

use crate::eps::BAND_EPS;

/// The x extent of a convex polygon within the band `y0..y1`, or `None`. The band's edges count: a vertex on one, or a
/// side lying along one, is within it (`band_xrange` of `seoul_landscape_geom.py`).
#[must_use]
pub fn band_xrange(poly: &[Vec2], y0: f64, y1: f64) -> Option<(f64, f64)> {
    let e = BAND_EPS;
    let n = poly.len();
    let mut xs = Vec::new();
    for i in 0..n {
        let (a, b) = (poly[(i + n - 1) % n], poly[i]);
        if y0 - e <= b.y && b.y <= y1 + e {
            xs.push(b.x);
        }
        for y in [y0, y1] {
            if (a.y - y) * (b.y - y) < 0.0 && y0 - e < y && y < y1 + e {
                xs.push(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x));
            }
        }
    }
    let lo = xs.iter().copied().reduce(f64::min)?;
    let hi = xs.iter().copied().reduce(f64::max)?;
    Some((lo, hi))
}

/// [`band_xrange`] where the polygon overlaps the band `y0..y1` with some height, else `None`: a polygon that only
/// touches the band (a vertex or a side on one of its edges) does not overlap it (`band_overlap_xrange`).
#[must_use]
pub fn band_overlap_xrange(poly: &[Vec2], y0: f64, y1: f64) -> Option<(f64, f64)> {
    let lo = poly.iter().map(|p| p.y).reduce(f64::min)?;
    let hi = poly.iter().map(|p| p.y).reduce(f64::max)?;
    if hi.min(y1) - lo.max(y0) <= BAND_EPS {
        return None;
    }
    band_xrange(poly, y0, y1)
}

/// The y extent of a convex polygon within the band `x0..x1`, or `None` (`band_yrange`).
#[must_use]
pub fn band_yrange(poly: &[Vec2], x0: f64, x1: f64) -> Option<(f64, f64)> {
    let swapped: Vec<Vec2> = poly.iter().map(|p| Vec2::new(p.y, p.x)).collect();
    band_xrange(&swapped, x0, x1)
}

/// A hit's order as the Python's tuple `(y, (ux, uy))`.
fn hit_cmp(a: &(f64, Vec2), b: &(f64, Vec2)) -> Ordering {
    a.0.total_cmp(&b.0)
        .then(a.1.x.total_cmp(&b.1.x))
        .then(a.1.y.total_cmp(&b.1.y))
}

/// Where the upright line at `x` meets the polygon's upper (`upper`) or lower side: `(y, that side's unit direction)`,
/// or `None`; of equal hits the first (`edge_hit` of `seoul_landscape_geom.py`, its `max` or `min` of tuples).
#[must_use]
pub fn edge_hit(poly: &[Vec2], x: f64, upper: bool) -> Option<(f64, Vec2)> {
    let n = poly.len();
    let mut best: Option<(f64, Vec2)> = None;
    for i in 0..n {
        let (a, b) = (poly[(i + n - 1) % n], poly[i]);
        if a.x != b.x && (a.x - x) * (b.x - x) <= 0.0 {
            let ln = hypot(b.x - a.x, b.y - a.y);
            let hit = (
                a.y + (x - a.x) / (b.x - a.x) * (b.y - a.y),
                Vec2::new((b.x - a.x) / ln, (b.y - a.y) / ln),
            );
            let better = best.as_ref().is_none_or(|cur| {
                let o = hit_cmp(&hit, cur);
                if upper {
                    o == Ordering::Greater
                } else {
                    o == Ordering::Less
                }
            });
            if better {
                best = Some(hit);
            }
        }
    }
    best
}

/// The x spans `(lo, hi)`, west to east, of the segments that run along the polygon's lower side (each one's midpoint
/// south of where the upright line through it meets that side, [`edge_hit`]), merged where they lie within `gap` of
/// each other (`lower_spans` of `seoul_landscape_geom.py`).
#[must_use]
pub fn lower_spans(poly: &[Vec2], segments: &[(Vec2, Vec2)], gap: f64) -> Vec<(f64, f64)> {
    let mut spans: Vec<(f64, f64)> = segments
        .iter()
        .filter(|(a, b)| {
            let (mx, my) = ((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
            edge_hit(poly, mx, false).is_some_and(|(y, _)| my < y)
        })
        .map(|(a, b)| (a.x.min(b.x), a.x.max(b.x)))
        .collect();
    spans.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)));
    let mut out: Vec<(f64, f64)> = Vec::new();
    for (lo, hi) in spans {
        match out.last_mut() {
            Some(last) if lo <= last.1 + gap => last.1 = last.1.max(hi),
            _ => out.push((lo, hi)),
        }
    }
    out
}

/// `x` moved into the nearest of `spans`, each shrunk by `inset` at both ends; the first of equals; `None` when none is
/// longer than that (`nearest_in` of `seoul_landscape_geom.py`).
#[must_use]
pub fn nearest_in(spans: &[(f64, f64)], x: f64, inset: f64) -> Option<f64> {
    let mut best: Option<f64> = None;
    for &(lo, hi) in spans {
        if hi - lo < 2.0 * inset {
            continue;
        }
        let q = x.max(lo + inset).min(hi - inset);
        if best.is_none_or(|b| (q - x).abs() < (b - x).abs()) {
            best = Some(q);
        }
    }
    best
}

#[cfg(test)]
mod tests {
    use super::*;

    const EPS: f64 = 1e-12;

    fn square() -> Vec<Vec2> {
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 10.0),
            Vec2::new(0.0, 10.0),
        ]
    }

    fn diamond() -> Vec<Vec2> {
        vec![
            Vec2::new(0.0, -10.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(0.0, 10.0),
            Vec2::new(-10.0, 0.0),
        ]
    }

    #[test]
    fn a_band_through_a_diamond_takes_its_widest_crossing() {
        assert_eq!(band_xrange(&diamond(), 2.0, 4.0), Some((-8.0, 8.0)));
        assert_eq!(band_xrange(&diamond(), 20.0, 30.0), None);
        // a vertex on the band's edge counts, but isn't an overlap
        assert_eq!(band_xrange(&diamond(), 10.0, 12.0), Some((0.0, 0.0)));
        assert_eq!(band_overlap_xrange(&diamond(), 10.0, 12.0), None);
        assert_eq!(band_overlap_xrange(&diamond(), 2.0, 4.0), Some((-8.0, 8.0)));
        assert_eq!(band_yrange(&diamond(), 2.0, 4.0), Some((-8.0, 8.0)));
    }

    #[test]
    fn an_upright_line_meets_the_upper_and_lower_sides() {
        let (y, u) = edge_hit(&diamond(), 5.0, true).unwrap();
        assert!((y - 5.0).abs() < EPS && u.x < 0.0);
        let (y, _) = edge_hit(&diamond(), 5.0, false).unwrap();
        assert!((y + 5.0).abs() < EPS);
        assert!(edge_hit(&diamond(), 11.0, true).is_none());
        // the square's upright sides are skipped
        let (y, _) = edge_hit(&square(), 0.0, true).unwrap();
        assert!((y - 10.0).abs() < EPS);
    }

    #[test]
    fn runs_south_of_the_lower_side_merge_within_the_gap() {
        let segs = [
            (Vec2::new(1.0, -5.0), Vec2::new(3.0, -5.0)),
            (Vec2::new(3.05, -5.0), Vec2::new(6.0, -5.0)),
            (Vec2::new(8.0, -5.0), Vec2::new(9.0, -5.0)),
            (Vec2::new(2.0, 15.0), Vec2::new(4.0, 15.0)),
        ];
        assert_eq!(lower_spans(&square(), &segs, 0.1), vec![(1.0, 6.0), (8.0, 9.0)]);
    }

    #[test]
    fn a_point_moves_into_the_nearest_span_less_its_inset() {
        let spans = [(0.0, 10.0), (20.0, 21.0), (30.0, 40.0)];
        assert_eq!(nearest_in(&spans, 12.0, 1.0), Some(9.0));
        assert_eq!(nearest_in(&spans, 25.0, 1.0), Some(31.0));
        // 9 and 31 lie 11 off 20: the first of equals
        assert_eq!(nearest_in(&spans, 20.0, 1.0), Some(9.0));
        assert_eq!(nearest_in(&[(0.0, 1.0)], 0.5, 1.0), None);
    }
}
