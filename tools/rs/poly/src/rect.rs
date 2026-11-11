//! Turned rects and their cuts against convex polygons (`seoul_landscape_geom.py`): a [`Rect`] is a centre, half-sizes
//! along its own axes `u` (at `yaw` degrees, counter-clockwise from plan +x) and `v` (`u` a quarter turn on), and the
//! yaw. [`clip`] cuts a rect back along one of its axes to clear a polygon; [`carve`] keeps what lies round the
//! polygon's box in the rect's axes; `crate::fit` builds the list cuts on them.
//!
//! The cuts take `min_piece`, the narrowest piece they keep ([`crate::eps::MIN_PIECE`] is the site's).

use geom::Vec2;
use geom::pymath::{hypot, radians};

use crate::convex::{edges, overlap};
use crate::eps::AXIS_EPS;
use crate::polygon::{ccw, rect_corners};

/// A turned rect.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rect {
    /// The centre.
    pub centre: Vec2,
    /// The half-size along `u`.
    pub hu: f64,
    /// The half-size along `v`.
    pub hv: f64,
    /// The bearing of `u`, degrees counter-clockwise from plan +x.
    pub yaw: f64,
}

/// What [`clip`] did to a rect.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Clipped {
    /// The rect doesn't meet the grown polygon: it stands as it was.
    Untouched,
    /// The rect cut back along one of its axes.
    Cut(Rect),
    /// Less than `min_piece` would be left: the rect goes.
    Gone,
}

impl Rect {
    /// A rect from its centre, half-sizes and yaw.
    #[must_use]
    pub const fn new(centre: Vec2, hu: f64, hv: f64, yaw: f64) -> Self {
        Self { centre, hu, hv, yaw }
    }

    /// The unit axes `(u, v)`.
    #[must_use]
    pub fn axes(&self) -> (Vec2, Vec2) {
        let a = radians(self.yaw);
        let u = Vec2::new(a.cos(), a.sin());
        (u, u.perp())
    }

    /// The four corners, counter-clockwise from the `(-u, -v)` corner (`rect_pts` of `seoul_landscape_geom.py`).
    #[must_use]
    pub fn corners(&self) -> [Vec2; 4] {
        rect_corners(self.centre, 2.0 * self.hu, 2.0 * self.hv, self.yaw)
    }

    /// The distance from `p` to the rect, 0 inside (`dist_pt_rect` of `seoul_landscape_geom.py`).
    #[must_use]
    pub fn distance(&self, p: Vec2) -> f64 {
        let (u, v) = self.axes();
        let d = p - self.centre;
        hypot((d.dot(u).abs() - self.hu).max(0.0), (d.dot(v).abs() - self.hv).max(0.0))
    }

    /// The rect halved across its longer side (`u` on a tie): the `-` half, then the `+` half (`halves` of
    /// `seoul_landscape_geom.py`).
    #[must_use]
    pub fn halves(&self) -> [Self; 2] {
        let (u, v) = self.axes();
        if self.hu >= self.hv {
            let d = u * (self.hu / 2.0);
            let half = Self::new(self.centre, self.hu / 2.0, self.hv, self.yaw);
            [
                Self {
                    centre: self.centre - d,
                    ..half
                },
                Self {
                    centre: self.centre + d,
                    ..half
                },
            ]
        } else {
            let d = v * (self.hv / 2.0);
            let half = Self::new(self.centre, self.hu, self.hv / 2.0, self.yaw);
            [
                Self {
                    centre: self.centre - d,
                    ..half
                },
                Self {
                    centre: self.centre + d,
                    ..half
                },
            ]
        }
    }
}

/// The range `(lo, hi)` of the axis parameter that keeps a rect outside one polygon side (half-size `h` along the axis,
/// `ho` across), as `clip` works it.
fn kept_range(dot: f64, slack: f64, h: f64) -> (f64, f64) {
    if dot.abs() < AXIS_EPS {
        if slack <= 0.0 { (-h, h) } else { (1.0, 0.0) }
    } else if dot > 0.0 {
        ((slack / dot).max(-h), h)
    } else {
        (-h, (slack / dot).min(h))
    }
}

/// `r` cut back along one of its own axes so it lies wholly outside the convex polygon grown by `grow`, by the cut that
/// keeps the most area over every side of the polygon and both axes (the first on a tie): [`Clipped::Untouched`] when
/// they don't meet ([`overlap`]), [`Clipped::Gone`] when no cut keeps `min_piece` (`clip` of
/// `seoul_landscape_geom.py`).
#[must_use]
pub fn clip(r: &Rect, poly: &[Vec2], grow: f64, min_piece: f64) -> Clipped {
    if !overlap(&r.corners(), poly, grow) {
        return Clipped::Untouched;
    }
    let (u, v) = r.axes();
    let axes = [u, v];
    let mut best = Clipped::Gone;
    let mut best_area = 0.0;
    for e in edges(&ccw(poly)) {
        let need = e.offset + grow - e.normal.dot(r.centre);
        for k in 0..2 {
            let (ax, other) = (axes[k], axes[1 - k]);
            let (h, ho) = if k == 0 { (r.hu, r.hv) } else { (r.hv, r.hu) };
            let slack = need + ho * e.normal.dot(other).abs();
            let (lo, hi) = kept_range(e.normal.dot(ax), slack, h);
            if hi - lo >= min_piece && (hi - lo) * ho > best_area {
                best_area = (hi - lo) * ho;
                let centre = r.centre + ax * (0.5 * (lo + hi));
                let half = 0.5 * (hi - lo);
                best = Clipped::Cut(if k == 0 {
                    Rect::new(centre, half, r.hv, r.yaw)
                } else {
                    Rect::new(centre, r.hu, half, r.yaw)
                });
            }
        }
    }
    best
}

/// `r` less the box (in `r`'s own axes) of the convex polygon grown by `grow`: up to four rects round it, two the full
/// length either side across `v`, two between them along `u`, each at least `min_piece` both ways; a strip across `v`
/// thinner than `min_piece` isn't kept and the middle pieces run to that edge instead. `[r]` when they don't meet
/// (`carve` of `seoul_landscape_geom.py`).
#[must_use]
pub fn carve(r: &Rect, poly: &[Vec2], grow: f64, min_piece: f64) -> Vec<Rect> {
    if !overlap(&r.corners(), poly, grow) {
        return vec![*r];
    }
    let (u, v) = r.axes();
    let span = |axis: Vec2| {
        poly.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), p| {
            let d = (*p - r.centre).dot(axis);
            (lo.min(d), hi.max(d))
        })
    };
    let ((pu0, pu1), (pv0, pv1)) = (span(u), span(v));
    let (u0, u1) = ((pu0 - grow).max(-r.hu), (pu1 + grow).min(r.hu));
    let (mut v0, mut v1) = ((pv0 - grow).max(-r.hv), (pv1 + grow).min(r.hv));
    if v0 + r.hv < min_piece {
        v0 = -r.hv;
    }
    if r.hv - v1 < min_piece {
        v1 = r.hv;
    }
    let mut out = Vec::with_capacity(4);
    let mut add = |ua: f64, ub: f64, va: f64, vb: f64| {
        if ub - ua >= min_piece && vb - va >= min_piece {
            let centre = r.centre + u * (0.5 * (ua + ub)) + v * (0.5 * (va + vb));
            out.push(Rect::new(centre, 0.5 * (ub - ua), 0.5 * (vb - va), r.yaw));
        }
    };
    add(-r.hu, r.hu, -r.hv, v0);
    add(-r.hu, r.hu, v1, r.hv);
    add(-r.hu, u0, v0, v1);
    add(u1, r.hu, v0, v1);
    out
}

/// The corners of what [`clip`] took off `r` to leave `q` (`None`: all of `r`), `[]` when nothing was taken; a clip
/// cuts one end off along one axis (`removed_part` of `seoul_landscape_geom.py`).
#[must_use]
pub fn removed_part(r: &Rect, q: Option<&Rect>) -> Vec<Vec2> {
    let Some(q) = q else {
        return r.corners().to_vec();
    };
    let (u, v) = r.axes();
    let (du, dv) = ((q.centre - r.centre).dot(u), (q.centre - r.centre).dot(v));
    let ends = |d: f64, kept: f64, h: f64| {
        let (lo, hi) = if d - kept > -h + AXIS_EPS {
            (-h, d - kept)
        } else {
            (d + kept, h)
        };
        (0.5 * (lo + hi), 0.5 * (hi - lo))
    };
    if q.hu < r.hu - AXIS_EPS {
        let (m, h) = ends(du, q.hu, r.hu);
        return Rect::new(r.centre + u * m, h, r.hv, r.yaw).corners().to_vec();
    }
    if q.hv < r.hv - AXIS_EPS {
        let (m, h) = ends(dv, q.hv, r.hv);
        return Rect::new(r.centre + v * m, r.hu, h, r.yaw).corners().to_vec();
    }
    Vec::new()
}
