//! Simple polygons: the simplicity test and straight-run removal, which triangulation, convex parts and offsets check
//! their input with.

use geom::Vec2;

use crate::eps::{LENGTH_EPS, MIN_POLYGON_SIDES, SIMPLE_AREA_EPS};
use crate::locate::segments_meet;
use crate::polygon::{cross3, signed_area, turn_cross};

/// The first side (by its start corner, then the other side's) that meets a side other than its two neighbours, or
/// `None` when no two do.
#[must_use]
pub fn first_crossing(poly: &[Vec2]) -> Option<(usize, usize)> {
    let n = poly.len();
    for i in 0..n {
        for j in i + 1..n {
            if j == i + 1 || (i == 0 && j == n - 1) {
                continue;
            }
            if segments_meet(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]) {
                return Some((i, j));
            }
        }
    }
    None
}

/// Whether a polygon of three or more corners has an area over [`SIMPLE_AREA_EPS`] and no two sides meeting but
/// neighbours at their shared corner (`is_simple` of `seoul_landscape_geom.py`).
#[must_use]
pub fn is_simple(poly: &[Vec2]) -> bool {
    poly.len() >= MIN_POLYGON_SIDES && signed_area(poly).abs() > SIMPLE_AREA_EPS && first_crossing(poly).is_none()
}

/// The polygon without corners on a straight run: a corner whose turn's cross product is within `eps` times its first
/// side's length (at least 1) is dropped, and the scan steps back one, while more than three corners are left
/// (`drop_collinear` of `seoul_landscape_geom.py`; [`crate::eps::COLLINEAR_EPS`] is its default `eps`).
#[must_use]
pub fn drop_collinear(poly: &[Vec2], eps: f64) -> Vec<Vec2> {
    let mut out = poly.to_vec();
    let mut i = 0;
    while out.len() > MIN_POLYGON_SIDES && i < out.len() {
        let n = out.len();
        let (a, b, c) = (out[(i + n - 1) % n], out[i], out[(i + 1) % n]);
        if turn_cross(a, b, c).abs() <= eps * (b - a).length().max(1.0) {
            out.remove(i);
            i = i.saturating_sub(1);
        } else {
            i += 1;
        }
    }
    out
}

/// The polygon without repeated corners or corners on a straight run between their neighbours: a corner whose
/// neighbours lie within [`LENGTH_EPS`] of each other, or which lies within [`LENGTH_EPS`] of the line through them, is
/// dropped, from the start again, while three or more are left (`_straightened` of `seoul_stadium_geom.py`).
#[must_use]
pub fn straightened(poly: &[Vec2]) -> Vec<Vec2> {
    let mut pts = poly.to_vec();
    'scan: while pts.len() >= MIN_POLYGON_SIDES {
        let n = pts.len();
        for i in 0..n {
            let (a, b, c) = (pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n]);
            let base = (c - a).length();
            if base <= LENGTH_EPS || cross3(a, b, c).abs() <= LENGTH_EPS * base {
                pts.remove(i);
                continue 'scan;
            }
        }
        break;
    }
    pts
}
