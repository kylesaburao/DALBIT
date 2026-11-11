//! Polygon basics: sides, areas, winding, centroids, and the shape builders (regular polygons, turned rectangles).
//!
//! A polygon is a slice of corners in boundary order, closed implicitly (the last corner joins the first), either
//! way round unless a function says otherwise.

use geom::Vec2;
use geom::pymath::radians;

use crate::eps::{AREA_EPS, CENTROID_AREA_EPS, MIN_POLYGON_SIDES};
use crate::error::{PolyError, Result, finite, finite_points};

/// One full turn, degrees.
const FULL_TURN_DEG: f64 = 360.0;

/// Which way a polygon runs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Orientation {
    /// Counter-clockwise: positive area.
    Ccw,
    /// Clockwise: negative area.
    Cw,
    /// No area (within [`AREA_EPS`]).
    Degenerate,
}

/// The sides `(a, b)` in boundary order, the last from the last corner back to the first.
pub fn sides(poly: &[Vec2]) -> impl Iterator<Item = (Vec2, Vec2)> + '_ {
    poly.iter().copied().zip(poly.iter().copied().cycle().skip(1))
}

/// `(a - o) x (b - o)`: positive when `o, a, b` turn left (`_cross` of `seoul_stadium_geom.py`).
#[must_use]
pub fn cross3(o: Vec2, a: Vec2, b: Vec2) -> f64 {
    (a - o).cross(b - o)
}

/// `(b - a) x (c - b)`: positive when the path `a, b, c` turns left at `b` (`turn_cross` of `seoul_landscape_geom.py`).
#[must_use]
pub fn turn_cross(a: Vec2, b: Vec2, c: Vec2) -> f64 {
    (b - a).cross(c - b)
}

/// The signed area, positive counter-clockwise (the shoelace sum, taken about the first corner so plan-scale
/// coordinates lose no precision); 0 for fewer than three corners.
#[must_use]
pub fn signed_area(poly: &[Vec2]) -> f64 {
    let Some(&o) = poly.first() else {
        return 0.0;
    };
    0.5 * sides(poly).map(|(a, b)| (a - o).cross(b - o)).sum::<f64>()
}

/// The area (either winding).
#[must_use]
pub fn area(poly: &[Vec2]) -> f64 {
    signed_area(poly).abs()
}

/// Which way the polygon runs; [`Orientation::Degenerate`] when its area is at most [`AREA_EPS`].
#[must_use]
pub fn orientation(poly: &[Vec2]) -> Orientation {
    let a = signed_area(poly);
    if a > AREA_EPS {
        Orientation::Ccw
    } else if a < -AREA_EPS {
        Orientation::Cw
    } else {
        Orientation::Degenerate
    }
}

/// The polygon counter-clockwise: kept when its area is positive, else reversed (`ccw` of `seoul_landscape_geom.py`).
#[must_use]
pub fn ccw(poly: &[Vec2]) -> Vec<Vec2> {
    let mut out = poly.to_vec();
    if signed_area(poly) <= 0.0 {
        out.reverse();
    }
    out
}

/// The polygon without repeated corners: each corner equal to the one before dropped, and the last while it equals the
/// first.
#[must_use]
pub fn drop_repeats(poly: &[Vec2]) -> Vec<Vec2> {
    let mut out: Vec<Vec2> = Vec::with_capacity(poly.len());
    for p in poly {
        if out.last() != Some(p) {
            out.push(*p);
        }
    }
    while out.len() > 1 && out.first() == out.last() {
        out.pop();
    }
    out
}

/// The vertex mean: a sort key for where a polygon stands, not its centre (`poly_center` of
/// `seoul_landscape_geom.py`). An error for no corners.
pub fn vertex_mean(poly: &[Vec2]) -> Result<Vec2> {
    if poly.is_empty() {
        return Err(PolyError::TooFewPoints {
            what: "vertex_mean",
            count: 0,
        });
    }
    #[allow(clippy::cast_precision_loss)]
    let n = poly.len() as f64;
    Ok(poly.iter().fold(Vec2::ZERO, |s, p| s + *p) * (1.0 / n))
}

/// The area centroid of one or more simple polygons, each weighted by its signed area (`poly_centroid` of
/// `seoul_landscape_geom.py`). An error when they enclose less than [`CENTROID_AREA_EPS`].
pub fn centroid(polys: &[&[Vec2]]) -> Result<Vec2> {
    const WHAT: &str = "centroid";
    let (mut total, mut sx, mut sy) = (0.0, 0.0, 0.0);
    for poly in polys {
        finite_points(WHAT, poly)?;
        let Some(&o) = poly.first() else {
            continue;
        };
        for (a, b) in sides(poly) {
            let (p, q) = (a - o, b - o);
            let c = p.cross(q);
            total += c / 2.0;
            sx += (p.x + q.x + 3.0 * o.x) * c / 6.0;
            sy += (p.y + q.y + 3.0 * o.y) * c / 6.0;
        }
    }
    if total.abs() < CENTROID_AREA_EPS {
        return Err(PolyError::ZeroArea { what: WHAT });
    }
    Ok(Vec2::new(sx / total, sy / total))
}

/// The `n` corners of the regular polygon inscribed in radius `r` about `centre`, counter-clockwise, the first at
/// `phase_deg` (`regular_polygon` of `seoul_stadium_geom.py`). An error for fewer than three sides or a value that
/// isn't finite.
pub fn regular_polygon(centre: Vec2, r: f64, n: usize, phase_deg: f64) -> Result<Vec<Vec2>> {
    const WHAT: &str = "regular_polygon";
    if n < MIN_POLYGON_SIDES {
        return Err(PolyError::TooFewPoints { what: WHAT, count: n });
    }
    finite_points(WHAT, &[centre])?;
    finite(WHAT, r)?;
    finite(WHAT, phase_deg)?;
    #[allow(clippy::cast_precision_loss)]
    let step = FULL_TURN_DEG / n as f64;
    Ok((0..n)
        .map(|i| {
            #[allow(clippy::cast_precision_loss)]
            let a = radians(phase_deg + i as f64 * step);
            centre + Vec2::new(a.cos(), a.sin()) * r
        })
        .collect())
}

/// A rectangle's corners, counter-clockwise from its `(-, -)` corner: `sx` along the bearing `yaw_deg` (counter-
/// clockwise from plan +x), `sy` across, centred on `centre` (`rect` of `seoul_stadium_geom.py`, `rect_corners` of
/// `seoul_roof_pieces.py`; `rect_pts` of `seoul_landscape_geom.py` with `sx = 2 hu`, `sy = 2 hv`).
#[must_use]
pub fn rect_corners(centre: Vec2, sx: f64, sy: f64, yaw_deg: f64) -> [Vec2; 4] {
    let a = radians(yaw_deg);
    let u = Vec2::new(a.cos(), a.sin());
    let v = u.perp();
    let (hu, hv) = (0.5 * sx, 0.5 * sy);
    [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)].map(|(su, sv)| centre + u * (su * hu) + v * (sv * hv))
}
