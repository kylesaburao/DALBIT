//! The strip fill (`strip_fill_parts` of `seoul_stadium_geom.py`): the region inside a convex outer polygon, outside an
//! optional convex inner one (an annulus) and outside every convex hole, cut into horizontal strips at every corner's y
//! and every y where a hole's side crosses another polygon's side. Holes may cross the outer or inner boundary, lie
//! partly or wholly outside the region and overlap each other: each strip's spans are the outer span less the union of
//! the inner and hole spans. Inside a strip no two boundaries cross and each is one straight side, so each span is a
//! [`Trapezoid`]. Strips under [`LENGTH_EPS`] high are left out (a gap that thin, nothing more), as are spans under
//! [`LENGTH_EPS`] wide at both ends; strips lower than `min_height` go to [`StripFill::dropped`], never lost.

use geom::Vec2;

use crate::convex::{convex_ccw, inside_convex};
use crate::eps::LENGTH_EPS;
use crate::error::{PolyError, Result, non_negative};
use crate::polygon::sides;

/// One span of a strip: `xl0..xr0` at `y0` and `xl1..xr1` at `y1`, either side possibly slanted.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Trapezoid {
    /// The strip's lower y.
    pub y0: f64,
    /// The strip's upper y.
    pub y1: f64,
    /// The span's left x at `y0`.
    pub xl0: f64,
    /// The span's right x at `y0`.
    pub xr0: f64,
    /// The span's left x at `y1`.
    pub xl1: f64,
    /// The span's right x at `y1`.
    pub xr1: f64,
}

impl Trapezoid {
    /// The four corners, counter-clockwise from the lower left (`trapezoid_polygon` of `seoul_stadium_geom.py`).
    #[must_use]
    pub fn polygon(&self) -> [Vec2; 4] {
        [
            Vec2::new(self.xl0, self.y0),
            Vec2::new(self.xr0, self.y0),
            Vec2::new(self.xr1, self.y1),
            Vec2::new(self.xl1, self.y1),
        ]
    }
}

/// What [`strip_fill_parts`] gives: the spans of the strips at least `min_height` high, and those of the lower ones.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct StripFill {
    /// The spans of strips at least `min_height` high.
    pub kept: Vec<Trapezoid>,
    /// The spans of the lower strips, left open for the caller to account for.
    pub dropped: Vec<Trapezoid>,
}

/// A span side within a strip: one polygon side `(p, q)`, never level.
type Bound = (Vec2, Vec2);

/// The x where the side crosses the line `y`.
fn x_at((p, q): Bound, y: f64) -> f64 {
    p.x + (y - p.y) * (q.x - p.x) / (q.y - p.y)
}

/// The y where sides `e` and `f` cross, or `None` when they are parallel or apart.
fn crossing_y((p, q): Bound, (r, t): Bound) -> Option<f64> {
    let d = (q - p).cross(t - r);
    if d == 0.0 {
        return None;
    }
    let s = (r - p).cross(t - r) / d;
    let u = (r - p).cross(q - p) / d;
    ((0.0..=1.0).contains(&s) && (0.0..=1.0).contains(&u)).then_some(p.y + s * (q.y - p.y))
}

/// Whether the two sides' boxes are apart.
fn boxes_apart((a, b): Bound, (c, d): Bound) -> bool {
    a.x.max(b.x) < c.x.min(d.x)
        || c.x.max(d.x) < a.x.min(b.x)
        || a.y.max(b.y) < c.y.min(d.y)
        || c.y.max(d.y) < a.y.min(b.y)
}

/// Every y where a hole's side crosses a side of another polygon (the rings, or a later hole).
fn crossing_ys(rings: &[Vec<Vec2>], holes: &[Vec<Vec2>]) -> Vec<f64> {
    let mut ys = Vec::new();
    for (i, h) in holes.iter().enumerate() {
        for poly in rings.iter().chain(holes.iter().skip(i + 1)) {
            for e in sides(h) {
                for f in sides(poly) {
                    if !boxes_apart(e, f)
                        && let Some(y) = crossing_y(e, f)
                    {
                        ys.push(y);
                    }
                }
            }
        }
    }
    ys
}

/// The polygon's left and right sides crossing the line `y` (half-open, so a corner counts once), or `None` when the
/// line misses it.
fn side_edges(poly: &[Vec2], y: f64) -> Option<(Bound, Bound)> {
    let mut crossings: Vec<(f64, Bound)> = sides(poly)
        .filter(|(p, q)| (p.y <= y) != (q.y <= y))
        .map(|e| (x_at(e, y), e))
        .collect();
    if crossings.len() < 2 {
        return None;
    }
    crossings.sort_by(|a, b| a.0.total_cmp(&b.0));
    Some((crossings.first()?.1, crossings.last()?.1))
}

/// The union of the cutters' spans at `ym`, as disjoint spans left to right.
fn cut_union(cutters: &[Vec<Vec2>], ym: f64) -> Vec<(Bound, Bound)> {
    let mut cuts: Vec<(Bound, Bound)> = cutters.iter().filter_map(|c| side_edges(c, ym)).collect();
    cuts.sort_by(|a, b| x_at(a.0, ym).total_cmp(&x_at(b.0, ym)));
    let mut merged: Vec<(Bound, Bound)> = Vec::new();
    for (left, right) in cuts {
        match merged.last_mut() {
            Some(last) if x_at(left, ym) <= x_at(last.1, ym) => {
                if x_at(right, ym) > x_at(last.1, ym) {
                    last.1 = right;
                }
            }
            _ => merged.push((left, right)),
        }
    }
    merged
}

/// The spans at `ym`: the outer polygon's span less the cutters' union, left to right.
fn strip_spans(outer: &[Vec2], cutters: &[Vec<Vec2>], ym: f64) -> Vec<(Bound, Bound)> {
    let Some((mut left, end)) = side_edges(outer, ym) else {
        return Vec::new();
    };
    let mut spans = Vec::new();
    for (cut_left, cut_right) in cut_union(cutters, ym) {
        if x_at(cut_right, ym) <= x_at(left, ym) {
            continue;
        }
        if x_at(cut_left, ym) >= x_at(end, ym) {
            break;
        }
        if x_at(cut_left, ym) > x_at(left, ym) {
            spans.push((left, cut_left));
        }
        left = cut_right;
    }
    if x_at(left, ym) < x_at(end, ym) {
        spans.push((left, end));
    }
    spans
}

/// The span between two strip boundaries as a trapezoid, `None` when it has no width; an error when they cross.
fn span_trapezoid(y0: f64, y1: f64, left: Bound, right: Bound) -> Result<Option<Trapezoid>> {
    let t = Trapezoid {
        y0,
        y1,
        xl0: x_at(left, y0),
        xr0: x_at(right, y0),
        xl1: x_at(left, y1),
        xr1: x_at(right, y1),
    };
    if t.xr0 - t.xl0 < -LENGTH_EPS || t.xr1 - t.xl1 < -LENGTH_EPS {
        return Err(PolyError::StripCross { y0, y1 });
    }
    Ok((t.xr0 - t.xl0 >= LENGTH_EPS || t.xr1 - t.xl1 >= LENGTH_EPS).then_some(t))
}

/// The strip fill of the region (module doc), bottom to top and left to right. An error when a polygon isn't convex
/// ([`convex_ccw`]), a corner of the inner polygon lies more than [`LENGTH_EPS`] outside the outer one, or `min_height`
/// is negative or not finite.
pub fn strip_fill_parts(
    outer: &[Vec2],
    inner: Option<&[Vec2]>,
    holes: &[&[Vec2]],
    min_height: f64,
) -> Result<StripFill> {
    const WHAT: &str = "strip_fill_parts";
    let min_height = non_negative(WHAT, min_height)?;
    let mut rings = vec![convex_ccw(outer)?];
    if let Some(inner) = inner {
        let ring = convex_ccw(inner)?;
        if !ring.iter().all(|v| inside_convex(&rings[0], *v, -LENGTH_EPS)) {
            return Err(PolyError::Outside { what: WHAT });
        }
        rings.push(ring);
    }
    let holes = holes.iter().map(|h| convex_ccw(h)).collect::<Result<Vec<_>>>()?;
    let cutters: Vec<Vec<Vec2>> = rings.iter().skip(1).chain(holes.iter()).cloned().collect();
    let mut ys: Vec<f64> = rings.iter().chain(holes.iter()).flatten().map(|p| p.y).collect();
    ys.extend(crossing_ys(&rings, &holes));
    let (low, high) = rings[0].iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), p| {
        (lo.min(p.y), hi.max(p.y))
    });
    ys.retain(|y| (low..=high).contains(y));
    ys.sort_by(f64::total_cmp);
    ys.dedup();
    let mut fill = StripFill::default();
    for w in ys.windows(2) {
        let (ya, yb) = (w[0], w[1]);
        if yb - ya < LENGTH_EPS {
            continue;
        }
        let into = if yb - ya >= min_height {
            &mut fill.kept
        } else {
            &mut fill.dropped
        };
        for (left, right) in strip_spans(&rings[0], &cutters, 0.5 * (ya + yb)) {
            if let Some(t) = span_trapezoid(ya, yb, left, right)? {
                into.push(t);
            }
        }
    }
    Ok(fill)
}
