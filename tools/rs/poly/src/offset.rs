//! Offsets: a convex or simple polygon's sides moved out (or in) by a distance with mitred corners, one corner per
//! corner, and an open polyline moved to one side.
//!
//! Each corner `p` between sides with outward unit normals `a` (the side arriving) and `b` (the side leaving) moves to
//! `p + (a + b) d / (1 + a . b)`, where both moved sides' lines meet: the convex offsets of `seoul_below_base.grow`,
//! `seoul_stadium_entrances.grow`, `seoul_stadium_stage._offset`, `seoul_towers_drum_line.offset`,
//! `seoul_towers_layout.inset` (`d` inward) and the vertex-wise inset of `seoul_towers_facade.inset`, which all give
//! this point. A corner on a straight run (`a = b`) moves `d` along the shared normal. The mitre runs
//! `|d| sqrt(2 / (1 + a . b))` from the corner; past `limit` times `|d|` the offset is a [`PolyError::MitreLimit`]
//! error (a doubling-back corner, `a . b = -1`, has no mitre at all). An inward offset whose side vanishes or turns
//! round (as `seoul_towerkit_planter._inset` refuses) is a [`PolyError::Collapsed`] error, as is a simple polygon's
//! offset that crosses itself.

use geom::Vec2;

use crate::convex::convex_ccw;
use crate::eps::{CHAIN_PARALLEL_EPS, LENGTH_EPS};
use crate::error::{PolyError, Result, finite, finite_points};
use crate::simple::first_crossing;
use crate::triangulate::prepared;

/// The outward unit normals of a counter-clockwise polygon's sides; an error naming the side when one has no length.
fn side_normals(what: &'static str, poly: &[Vec2]) -> Result<Vec<Vec2>> {
    let n = poly.len();
    (0..n)
        .map(|k| {
            let d = poly[(k + 1) % n] - poly[k];
            let ln = d.length();
            if ln > LENGTH_EPS {
                Ok(Vec2::new(d.y / ln, -d.x / ln))
            } else {
                Err(PolyError::Collapsed { what, side: k })
            }
        })
        .collect()
}

/// The mitred corners of a counter-clockwise polygon offset by `d` (outward positive), then checked: every side keeps
/// its direction and more than [`LENGTH_EPS`] of length.
fn mitred(what: &'static str, poly: &[Vec2], d: f64, limit: f64) -> Result<Vec<Vec2>> {
    finite(what, d)?;
    if !(limit.is_finite() && limit >= 1.0) {
        return Err(PolyError::InvalidValue { what, value: limit });
    }
    let normals = side_normals(what, poly)?;
    let n = poly.len();
    let floor = 2.0 / (limit * limit);
    let mut out = Vec::with_capacity(n);
    for k in 0..n {
        let (a, b) = (normals[(k + n - 1) % n], normals[k]);
        let denom = 1.0 + a.dot(b);
        if denom <= floor {
            let factor = if denom > 0.0 {
                (2.0 / denom).sqrt()
            } else {
                f64::INFINITY
            };
            return Err(PolyError::MitreLimit {
                what,
                vertex: k,
                factor,
            });
        }
        out.push(poly[k] + (a + b) * (d / denom));
    }
    for k in 0..n {
        let before = poly[(k + 1) % n] - poly[k];
        let after = out[(k + 1) % n] - out[k];
        if after.dot(before) <= LENGTH_EPS * before.length() {
            return Err(PolyError::Collapsed { what, side: k });
        }
    }
    Ok(out)
}

/// The convex polygon (either winding; returned counter-clockwise, one corner per corner of [`convex_ccw`]) with every
/// side moved `d` outward (negative: inward), mitred, with the mitre at most `limit` times `|d|`
/// ([`crate::eps::MITRE_LIMIT`] is the default). An error for input [`convex_ccw`] refuses, a mitre past the limit, or
/// an inward offset that makes a side vanish or turn round (module doc).
pub fn offset_convex(poly: &[Vec2], d: f64, limit: f64) -> Result<Vec<Vec2>> {
    mitred("offset_convex", &convex_ccw(poly)?, d, limit)
}

/// The simple polygon (either winding; returned counter-clockwise, one corner per corner left by
/// [`crate::triangulate::prepared`]) with every side moved `d` outward (negative: inward), mitred at every corner,
/// convex or reflex, as `seoul_towers_facade.inset` moves a concave outline. An error for input `prepared` refuses, a
/// mitre past the limit, a side that vanishes or turns round, or an outline that then crosses itself.
pub fn offset_simple(poly: &[Vec2], d: f64, limit: f64) -> Result<Vec<Vec2>> {
    const WHAT: &str = "offset_simple";
    let out = mitred(WHAT, &prepared(WHAT, poly)?, d, limit)?;
    match first_crossing(&out) {
        Some((side, _)) => Err(PolyError::Collapsed { what: WHAT, side }),
        None => Ok(out),
    }
}

/// The open polyline moved `d` to the left of its travel (negative: to the right): each segment's line moved, the
/// neighbours meeting at their mitred corners, the two ends square to their segments, and a corner between parallel
/// segments (a cross of their directions under [`CHAIN_PARALLEL_EPS`]) at the next segment's moved start
/// (`offset_chain` of `seoul_towers_layout.py`). An error for fewer than two points, a value that isn't finite, or a
/// segment of no length.
pub fn offset_chain(points: &[Vec2], d: f64) -> Result<Vec<Vec2>> {
    const WHAT: &str = "offset_chain";
    finite_points(WHAT, points)?;
    finite(WHAT, d)?;
    if points.len() < 2 {
        return Err(PolyError::TooFewPoints {
            what: WHAT,
            count: points.len(),
        });
    }
    let mut lines = Vec::with_capacity(points.len() - 1);
    for (k, w) in points.windows(2).enumerate() {
        let (a, b) = (w[0], w[1]);
        let t = (b - a)
            .normalise()
            .map_err(|_| PolyError::Collapsed { what: WHAT, side: k })?;
        let shift = t.perp() * d;
        lines.push((a + shift, b + shift, t));
    }
    let mut out = Vec::with_capacity(points.len());
    if let Some(&(start, _, _)) = lines.first() {
        out.push(start);
    }
    for w in lines.windows(2) {
        let ((p, _, t), (q, _, s)) = (w[0], w[1]);
        let den = t.cross(s);
        if den.abs() < CHAIN_PARALLEL_EPS {
            out.push(q);
            continue;
        }
        out.push(p + t * ((q - p).cross(s) / den));
    }
    if let Some(&(_, end, _)) = lines.last() {
        out.push(end);
    }
    Ok(out)
}
