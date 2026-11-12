//! A strip's stretches inside the domain and its cuts (`seoul_roof_skin._edge_ends`, `_stretches`, `_end_pieces`,
//! `_cuts`): where each edge enters and leaves over a stretch of the centre, and the head joints that cut it.

use geom::Vec2;

use crate::error::RoofError;
use crate::skin::consts::{END_PIECE_MIN, EPS, MIN_PIECE, MIN_STRETCH};
use crate::skin::strip::{Strip, spans};

/// Each edge's (entry, exit), plan.
pub type Ends = [[Vec2; 2]; 2];

/// `_edge_ends(strip, poly, k, c, near)`: edge k's first entry and last exit over its stretches inside the polygon that
/// overlap the centre's stretch c, clamped to c where the edge runs on past `near`.
pub fn edge_ends(
    strip: &Strip,
    poly: &[Vec2],
    k: usize,
    c: (f64, f64),
    near: (f64, f64),
) -> Result<Option<[Vec2; 2]>, RoofError> {
    let edge = strip.edges[k];
    let d = strip.d()?;
    let mut found = Vec::new();
    for (s0, s1) in spans(poly, edge) {
        let (ta, tb) = (strip.t_of(edge.at(s0))?, strip.t_of(edge.at(s1))?);
        if tb >= c.0 && ta <= c.1 {
            let s0 = if ta < near.0 {
                s0 + (c.0 - ta) / edge.e.dot(d)
            } else {
                s0
            };
            let s1 = if tb > near.1 {
                s1 - (tb - c.1) / edge.e.dot(d)
            } else {
                s1
            };
            found.push(edge.at(s0));
            found.push(edge.at(s1));
        }
    }
    let mut keyed = Vec::with_capacity(found.len());
    for p in found {
        keyed.push((strip.t_of(p)?, p));
    }
    let lo = keyed.iter().copied().reduce(|a, b| if b.0 < a.0 { b } else { a });
    let hi = keyed.iter().copied().reduce(|a, b| if b.0 > a.0 { b } else { a });
    Ok(lo.zip(hi).map(|(a, b)| [a.1, b.1]))
}

/// A stretch of a strip's centre inside the domain, with its edges' entries and exits (None when an edge is never
/// inside over it).
pub type Stretch = (f64, f64, Option<Ends>);

/// `_stretches(strip, poly)`: the stretches of the strip's centre inside the polygon (from t_min).
pub fn stretches(strip: &Strip, poly: &[Vec2]) -> Result<Vec<Stretch>, RoofError> {
    let mut sp = vec![(f64::NEG_INFINITY, f64::NEG_INFINITY)];
    sp.extend(
        spans(poly, strip.centre()?)
            .into_iter()
            .map(|(c0, c1)| (c0.max(strip.t_min), c1))
            .filter(|c| c.1 - c.0 >= MIN_STRETCH),
    );
    sp.push((f64::INFINITY, f64::INFINITY));
    let mut out = Vec::new();
    for n in 1..sp.len() - 1 {
        let (c0, c1) = sp[n];
        let near = (sp[n - 1].1, sp[n + 1].0);
        let e0 = edge_ends(strip, poly, 0, (c0, c1), near)?;
        let e1 = edge_ends(strip, poly, 1, (c0, c1), near)?;
        out.push((c0, c1, e0.zip(e1).map(|(a, b)| [a, b])));
    }
    Ok(out)
}

/// `_end_pieces(strip, t0, t1)`: the shortest end piece kept at each end of the stretch.
pub fn end_pieces(strip: &Strip, t0: f64, t1: f64) -> Result<(f64, f64), RoofError> {
    Ok((END_PIECE_MIN.min(strip.half(t0)?), END_PIECE_MIN.min(strip.half(t1)?)))
}

/// A cut: its t and its head ray (None at an end or a split).
pub type Cut = (f64, Option<i64>);

/// `_cuts(t0, t1, joints, piece_max, ends)`: t0, the head joints strictly inside (MIN_PIECE apart, the end pieces at
/// least `ends` long), t1; a stretch longer than piece_max split evenly.
#[must_use]
pub fn cuts(t0: f64, t1: f64, joints: &[Cut], piece_max: f64, ends: (f64, f64)) -> Vec<Cut> {
    let mut out: Vec<Cut> = vec![(t0, None)];
    for &(t, j) in joints {
        let last = out.last().map_or(t0, |c| c.0);
        if t - t0 >= ends.0 && t1 - t >= ends.1 && t - last > MIN_PIECE {
            out.push((t, j));
        }
    }
    out.push((t1, None));
    let mut split: Vec<Cut> = vec![out[0]];
    for w in out.windows(2) {
        let ((ta, _), (tb, jb)) = (w[0], w[1]);
        // A piece count: the stretch over piece_max, a few dozen at most.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        let n = (((tb - ta) / piece_max - EPS).ceil() as u32).max(1);
        for m in 1..n {
            split.push((ta + (tb - ta) * f64::from(m) / f64::from(n), None));
        }
        split.push((tb, jb));
    }
    split
}
