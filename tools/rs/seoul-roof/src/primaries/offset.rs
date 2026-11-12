//! A polygon offset by a gap, exactly, with each convex corner's arc written as circumscribed chords (design decision
//! 2): the region a tower edge keeps out of (an outline offset by SLOT_W, a member's keep-off by BEAM_GAP). Its
//! boundary is every side moved out by the gap and, at each convex corner, the chords tangent to the gap's circle
//! round the corner, so no chord comes nearer the polygon than the gap; a chord's corner stands at most [`FIT_TOL`]
//! further out (the sag `seoul_roof_slot.slot_edge` is given). [`Offset::boundary`] gives the boundary's segments,
//! each tagged with the side or corner it follows (the tower edge's near chain reads them); [`Offset::pieces`] the
//! region as convex plan pieces (the keep-out prisms).

use geom::Vec2;
use poly::triangulate::convex_parts;
use seoul_roofshell::consts::EPS;

use crate::primaries::error::{PrimaryError, Result};

/// `FIT_TOL` (`studio/context/seoul_roof_dims.py:111`): studs; the most a fit stands off its target, here the most a
/// circumscribed chord's corner stands past the gap (the slot edge's sag).
pub const FIT_TOL: f64 = 1e-3;

/// What a boundary segment follows.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Follows {
    /// Side `k` (from corner k to k + 1) moved out by the gap.
    Side(usize),
    /// A chord of the arc round corner `k`.
    Corner(usize),
}

/// One boundary segment, counter-clockwise round the region.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Segment {
    /// Its start.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// What it follows.
    pub follows: Follows,
}

/// A polygon (counter-clockwise) and the gap it is offset by.
#[derive(Clone, Debug, PartialEq)]
pub struct Offset {
    /// The polygon, counter-clockwise, no repeated corners.
    pub polygon: Vec<Vec2>,
    /// The gap.
    pub gap: f64,
}

/// One arc's chords round `c`, radius `gap`: the tangent point at `from`, the circumscribed corners, the tangent point
/// at `to` (unit directions from `c`, `to` counter-clockwise of `from` by under a half turn), as few chords as keep
/// each corner within [`FIT_TOL`] of the arc.
pub fn arc(c: Vec2, from: Vec2, to: Vec2, gap: f64) -> Vec<Vec2> {
    let a0 = from.y.atan2(from.x);
    let sweep = from.cross(to).atan2(from.dot(to));
    let step_max = 2.0 * (gap / (gap + FIT_TOL)).acos();
    // The sweep is under a half turn and the step a positive angle, so the count is small and positive.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let k = ((sweep / step_max).ceil() as usize).max(1);
    #[allow(clippy::cast_precision_loss)]
    let step = sweep / k as f64;
    let out_r = gap / (step / 2.0).cos();
    let mut pts = Vec::with_capacity(k + 2);
    pts.push(c + from * gap);
    for j in 0..k {
        #[allow(clippy::cast_precision_loss)]
        let a = a0 + (j as f64 + 0.5) * step;
        pts.push(c + Vec2::new(a.cos(), a.sin()) * out_r);
    }
    pts.push(c + to * gap);
    pts
}

/// The plan capsule round segment `a`-`b` by `gap` (every point within `gap` of it), its two half circles as
/// circumscribed chords, counter-clockwise: a convex polygon. An error for a segment of no length.
pub fn capsule(a: Vec2, b: Vec2, gap: f64) -> Result<Vec<Vec2>> {
    let d = (b - a).normalise()?;
    let n = Vec2::new(d.y, -d.x);
    let mut out = Vec::new();
    for (c, from) in [(b, n), (a, -n)] {
        let mid = Vec2::new(-from.y, from.x);
        let mut first = arc(c, from, mid, gap);
        first.pop();
        out.extend(first);
        out.extend(arc(c, mid, -from, gap));
    }
    Ok(out)
}

impl Offset {
    /// `polygon` (either way round) offset by `gap`. An error for fewer than three corners, a side of no length or a
    /// gap that isn't positive.
    pub fn new(polygon: &[Vec2], gap: f64) -> Result<Self> {
        let mut pts: Vec<Vec2> = Vec::with_capacity(polygon.len());
        for p in polygon {
            if pts.last() != Some(p) {
                pts.push(*p);
            }
        }
        while pts.len() > 1 && pts.first() == pts.last() {
            pts.pop();
        }
        if pts.len() < 3 || !(gap > 0.0 && gap.is_finite()) {
            return Err(PrimaryError::Offset {
                corners: pts.len(),
                gap,
            });
        }
        if poly::polygon::signed_area(&pts) < 0.0 {
            pts.reverse();
        }
        Ok(Self { polygon: pts, gap })
    }

    /// Side k's outward unit normal.
    fn normal(&self, k: usize) -> Result<Vec2> {
        let n = self.polygon.len();
        let (a, b) = (self.polygon[k], self.polygon[(k + 1) % n]);
        Ok(Vec2::new(b.y - a.y, a.x - b.x).normalise()?)
    }

    /// Whether corner k turns left (convex), past [`EPS`] as a cross product of unit sides.
    fn convex(&self, k: usize) -> Result<bool> {
        let n = self.polygon.len();
        Ok(self.normal((k + n - 1) % n)?.cross(self.normal(k)?) > EPS)
    }

    /// The arc round corner k, its tangent points included (empty at a corner that isn't convex).
    fn corner_arc(&self, k: usize) -> Result<Vec<Vec2>> {
        let n = self.polygon.len();
        if !self.convex(k)? {
            return Ok(Vec::new());
        }
        Ok(arc(
            self.polygon[k],
            self.normal((k + n - 1) % n)?,
            self.normal(k)?,
            self.gap,
        ))
    }

    /// The boundary's segments: each side moved out, then the chords round the corner it ends at.
    pub fn boundary(&self) -> Result<Vec<Segment>> {
        let n = self.polygon.len();
        let mut out = Vec::new();
        for k in 0..n {
            let shift = self.normal(k)? * self.gap;
            out.push(Segment {
                a: self.polygon[k] + shift,
                b: self.polygon[(k + 1) % n] + shift,
                follows: Follows::Side(k),
            });
            let next = (k + 1) % n;
            for w in self.corner_arc(next)?.windows(2) {
                out.push(Segment {
                    a: w[0],
                    b: w[1],
                    follows: Follows::Corner(next),
                });
            }
        }
        Ok(out)
    }

    /// The region as convex plan pieces: the polygon's convex parts, each side's band out to the gap and each convex
    /// corner's fan of chords.
    pub fn pieces(&self) -> Result<Vec<Vec<Vec2>>> {
        let n = self.polygon.len();
        let mut out = convex_parts(&self.polygon)?;
        for k in 0..n {
            let (a, b) = (self.polygon[k], self.polygon[(k + 1) % n]);
            let shift = self.normal(k)? * self.gap;
            out.push(vec![a, b, b + shift, a + shift]);
        }
        for k in 0..n {
            let fan = self.corner_arc(k)?;
            if !fan.is_empty() {
                out.push(std::iter::once(self.polygon[k]).chain(fan).collect());
            }
        }
        Ok(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square() -> Vec<Vec2> {
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 10.0),
            Vec2::new(0.0, 10.0),
        ]
    }

    fn seg_dist(p: Vec2, a: Vec2, b: Vec2) -> f64 {
        poly::locate::point_segment_distance(p, a, b)
    }

    #[test]
    fn chords_clear_the_corner_by_the_gap_and_sag_at_most_fit_tol() {
        let o = Offset::new(&square(), 2.0).unwrap();
        let b = o.boundary().unwrap();
        for s in &b {
            for c in &o.polygon {
                assert!(seg_dist(*c, s.a, s.b) >= 2.0 - 1e-12);
            }
            if let Follows::Corner(k) = s.follows {
                let c = o.polygon[k];
                assert!((s.a - c).length() <= 2.0 + FIT_TOL + 1e-12);
            }
        }
        // A closed loop: each segment starts where the one before it ends.
        for (i, s) in b.iter().enumerate() {
            let next = b[(i + 1) % b.len()];
            assert!((s.b - next.a).length() < 1e-12, "{i}");
        }
    }

    #[test]
    fn pieces_are_convex_and_a_reflex_corner_has_no_arc() {
        let l = vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 4.0),
            Vec2::new(4.0, 4.0),
            Vec2::new(4.0, 10.0),
            Vec2::new(0.0, 10.0),
        ];
        let o = Offset::new(&l, 1.0).unwrap();
        assert!(o.boundary().unwrap().iter().all(|s| s.follows != Follows::Corner(3)));
        for p in o.pieces().unwrap() {
            assert!(poly::convex::is_convex_any(&p), "{p:?}");
        }
        assert!(Offset::new(&l[..2], 1.0).is_err());
        assert!(Offset::new(&l, 0.0).is_err());
    }
}
