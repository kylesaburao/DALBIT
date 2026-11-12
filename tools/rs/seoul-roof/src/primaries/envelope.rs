//! The near side of a set of segments as seen from a root, between two rays (design decision 2's sweep from the root):
//! for each bearing the nearest segment the ray meets. Exact: the bearings where the nearest can change (the span's
//! ends, each segment's ends and each crossing of two segments) cut the span into intervals, each holding one nearest
//! segment, found at its middle; neighbouring intervals of one segment merge. Where the nearest segment changes
//! without the two meeting (a ray grazing a corner and running on to a farther boundary), the chain steps along the
//! ray: both points are kept. Bearings are offsets counter-clockwise from the right ray, so nothing wraps.

use geom::Vec2;
use geom::pymath::dist;
use seoul_roofshell::consts::{EPS, NEAR_TOL};
use seoul_roofshell::turn::{TURN, ccw_from};
use std::f64::consts::PI;

use crate::primaries::error::{PrimaryError, Result};

/// A segment with what it belongs to.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Tagged<T> {
    /// Its start.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// Its tag.
    pub tag: T,
}

/// One stretch of the near side: from offset `t0` to `t1` the ray meets `seg` first, at `p0` and `p1`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Stretch<T> {
    /// The start's offset from the right ray.
    pub t0: f64,
    /// The end's.
    pub t1: f64,
    /// The start point.
    pub p0: Vec2,
    /// The end point.
    pub p1: Vec2,
    /// The segment's tag.
    pub tag: T,
}

/// A vertex of the near chain: its point and the tags of the stretches ending and starting there (`None` at the
/// chain's ends).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ChainPoint<T> {
    /// The point.
    pub p: Vec2,
    /// The stretch ending here.
    pub before: Option<T>,
    /// The stretch starting here.
    pub after: Option<T>,
}

/// A segment's angular interval about the root (offsets, `lo <= hi`, possibly past the span either way) and its line.
struct Span {
    lo: f64,
    hi: f64,
    a: Vec2,
    e: Vec2,
}

/// The ray's distance to the segment's line at offset t (None when it runs along the line).
fn hit(root: Vec2, right: f64, s: &Span, t: f64) -> Option<f64> {
    let d = Vec2::new((right + t).cos(), (right + t).sin());
    let den = d.cross(s.e);
    if den.abs() < EPS {
        return None;
    }
    Some((s.a - root).cross(s.e) / den)
}

/// Where segments `p` and `q` cross (None when parallel or apart).
fn crossing(p: &Span, q: &Span) -> Option<Vec2> {
    let den = p.e.cross(q.e);
    if den.abs() < EPS {
        return None;
    }
    let w = q.a - p.a;
    let (u, v) = (w.cross(q.e) / den, w.cross(p.e) / den);
    ((0.0..=1.0).contains(&u) && (0.0..=1.0).contains(&v)).then(|| p.a + p.e * u)
}

/// The near side of `segs` from `root` between the ray at bearing `right` and the one `span` counter-clockwise of it
/// (under a half turn), as stretches in order. An error where a ray inside the span meets no segment.
pub fn near_side<T: Copy>(root: Vec2, segs: &[Tagged<T>], right: f64, span: f64) -> Result<Vec<Stretch<T>>> {
    let off = |p: Vec2| ccw_from(right, (p.y - root.y).atan2(p.x - root.x));
    let mut spans: Vec<(usize, Span)> = Vec::new();
    for (i, s) in segs.iter().enumerate() {
        let (ra, rb) = (s.a - root, s.b - root);
        let turn = ra.cross(rb).atan2(ra.dot(rb));
        if turn.abs() < EPS {
            continue; // along a ray: it never holds an interval
        }
        // Each end's own offset, so two segments sharing an end share its bearing exactly; one just clockwise of the
        // right ray is a negative offset.
        let signed = |p: Vec2| {
            let o = off(p);
            if o > PI { o - TURN } else { o }
        };
        let (oa, ob) = (signed(s.a), signed(s.b));
        let (lo, hi) = if oa <= ob { (oa, ob) } else { (ob, oa) };
        if hi <= 0.0 || lo >= span {
            continue;
        }
        spans.push((
            i,
            Span {
                lo,
                hi,
                a: s.a,
                e: s.b - s.a,
            },
        ));
    }
    let mut cuts = vec![0.0, span];
    for (k, (_, p)) in spans.iter().enumerate() {
        cuts.extend([p.lo, p.hi].into_iter().filter(|t| *t > 0.0 && *t < span));
        for (_, q) in &spans[k + 1..] {
            if p.hi < q.lo || q.hi < p.lo {
                continue;
            }
            if let Some(x) = crossing(p, q) {
                let t = off(x);
                if t > 0.0 && t < span {
                    cuts.push(t);
                }
            }
        }
    }
    cuts.sort_by(f64::total_cmp);
    cuts.dedup();
    let mut out: Vec<(f64, f64, usize)> = Vec::new();
    for w in cuts.windows(2) {
        let (t0, t1) = (w[0], w[1]);
        let mid = (t0 + t1) / 2.0;
        let mut best: Option<(f64, usize)> = None;
        for (k, (_, s)) in spans.iter().enumerate() {
            if s.lo > mid || s.hi < mid {
                continue;
            }
            if let Some(r) = hit(root, right, s, mid)
                && r > 0.0
                && best.is_none_or(|(b, _)| r < b)
            {
                best = Some((r, k));
            }
        }
        let (_, k) = best.ok_or(PrimaryError::RayMisses {
            what: "the tower edge's keep-outs",
            bearing: right + mid,
        })?;
        match out.last_mut() {
            Some(last) if last.2 == k => last.1 = t1,
            _ => out.push((t0, t1, k)),
        }
    }
    out.into_iter()
        .map(|(t0, t1, k)| {
            let (i, s) = &spans[k];
            let at = |t: f64| -> Result<Vec2> {
                let r = hit(root, right, s, t).ok_or(PrimaryError::RayMisses {
                    what: "a keep-out's side",
                    bearing: right + t,
                })?;
                Ok(root + Vec2::new((right + t).cos(), (right + t).sin()) * r)
            };
            Ok(Stretch {
                t0,
                t1,
                p0: at(t0)?,
                p1: at(t1)?,
                tag: segs[*i].tag,
            })
        })
        .collect()
}

/// The stretches as a chain from the right ray: one point where two meet, both where the chain steps along a ray; a
/// point within NEAR_TOL of the one before it is that one (`slot_edge`'s rule).
#[must_use]
pub fn chain<T: Copy>(stretches: &[Stretch<T>]) -> Vec<ChainPoint<T>> {
    let mut out: Vec<ChainPoint<T>> = Vec::new();
    for s in stretches {
        match out.last_mut() {
            Some(last) if dist(last.p, s.p0) <= NEAR_TOL => last.after = Some(s.tag),
            _ => out.push(ChainPoint {
                p: s.p0,
                before: None,
                after: Some(s.tag),
            }),
        }
        match out.last_mut() {
            Some(last) if dist(last.p, s.p1) <= NEAR_TOL => last.before = Some(s.tag),
            _ => out.push(ChainPoint {
                p: s.p1,
                before: Some(s.tag),
                after: None,
            }),
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn seg(a: (f64, f64), b: (f64, f64), tag: u8) -> Tagged<u8> {
        Tagged {
            a: Vec2::new(a.0, a.1),
            b: Vec2::new(b.0, b.1),
            tag,
        }
    }

    #[test]
    fn the_nearer_of_two_walls_wins_and_a_graze_steps_along_the_ray() {
        // A far wall x = 10 across the span, a near short wall x = 5 over y in [0, 2].
        let segs = [seg((10.0, -10.0), (10.0, 10.0), 0), seg((5.0, 0.0), (5.0, 2.0), 1)];
        let span = std::f64::consts::FRAC_PI_2;
        let s = near_side(Vec2::ZERO, &segs, -std::f64::consts::FRAC_PI_4, span).unwrap();
        let tags: Vec<u8> = s.iter().map(|x| x.tag).collect();
        assert_eq!(tags, [0, 1, 0]);
        let c = chain(&s);
        // The near wall's ends lie on rays that run on to the far wall: two points on each.
        assert_eq!(c.len(), 6);
        assert!((c[1].p - Vec2::new(10.0, 0.0)).length() < 1e-9);
        assert!((c[2].p - Vec2::new(5.0, 0.0)).length() < 1e-9);
    }

    #[test]
    fn crossing_walls_meet_at_one_point() {
        let segs = [seg((10.0, -10.0), (0.0, 10.0), 0), seg((0.0, -10.0), (10.0, 10.0), 1)];
        let s = near_side(Vec2::new(-20.0, 0.0), &segs, -0.3, 0.6).unwrap();
        let c = chain(&s);
        assert_eq!(c.len(), 3);
        assert!((c[1].p - Vec2::new(5.0, 0.0)).length() < 1e-9);
        assert!(near_side(Vec2::new(-20.0, 0.0), &segs[..1], 2.0, 0.5).is_err());
    }
}
