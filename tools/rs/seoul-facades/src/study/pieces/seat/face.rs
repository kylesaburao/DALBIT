//! `collarSeat`'s face frame and its small helpers (html lines 539 to 589 and 663 to 673): a plan point on the drum
//! face as (u along, d out), back to the study's plan, the collar's winding, where a line leaves the drum seam, a plan
//! box's extent on the face, the keep-outs a face box is cut round, and the convex hull of the outer doors' jambs.

use std::cmp::Ordering;

use crate::study::jsmath::js_hypot;
use crate::study::poly::{D2R, Edge, Poly, Pt, fpt};
use crate::study::site::{SiteEnv, clip_hp};

/// A face box: u from, u to, y from, y to, d from, d to (`[u0, u1, y0, y1, d0, d1]`).
pub type FaceBox = [f64; 6];

/// The thinnest a cut face box may be on any axis and still be drawn (html line 643, `> 0.05`).
pub(super) const MIN_SIDE: f64 = 0.05;
/// A box's corners as unit offsets about its centre (html line 614).
const CORNERS: [[f64; 2]; 4] = [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]];
/// The halving divisor (`/ 2`).
const HALF: f64 = 2.0;
/// The quadratic's two (`2 * A`) and four (`4 * A * C`).
const TWO: f64 = 2.0;
const FOUR: f64 = 4.0;

/// The drum face `f` of a tower on its site `env`, and the collar's winding (`WA`).
#[derive(Clone, Copy, Debug)]
pub struct Face<'a> {
    /// The face's edge.
    pub f: &'a Edge,
    /// The tower's site.
    pub env: SiteEnv<'a>,
    /// The collar outline's signed doubled area (`area(poly)`).
    pub wa: f64,
}

/// `area(P)`: the doubled signed area, as the study sums it.
pub fn area(p: &[Pt]) -> f64 {
    let mut a = 0.0;
    for i in 0..p.len() {
        let q = p[(i + 1) % p.len()];
        a += p[i][0] * q[1] - q[0] * p[i][1];
    }
    a
}

/// `lerp(a, b, t)`.
pub fn lerp(a: Pt, b: Pt, t: f64) -> Pt {
    [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]
}

impl<'a> Face<'a> {
    /// The face `f` on `env`, wound as `outline`.
    pub fn new(f: &'a Edge, env: SiteEnv<'a>, outline: &Poly) -> Self {
        Self {
            f,
            env,
            wa: area(&outline.pts),
        }
    }

    /// `ud(p)`: the plan point `p` as (u along the face, d out from it).
    pub fn ud(&self, p: Pt) -> Pt {
        let l = self.env.local(p);
        let f = self.f;
        [
            (l[0] - f.a[0]) * f.e[0] + (l[1] - f.a[1]) * f.e[1],
            (l[0] - f.a[0]) * f.n[0] + (l[1] - f.a[1]) * f.n[1],
        ]
    }

    /// `sp(q)`: the face point (u, d) in the study's frame.
    pub fn sp(&self, q: Pt) -> Pt {
        fpt(self.f, q[0], q[1])
    }

    /// `wind(P.map(sp))`: the face points in the study's frame, wound as the collar, point 0 kept first.
    pub fn wound(&self, p: &[Pt]) -> Poly {
        let mut pts: Vec<Pt> = p.iter().map(|q| self.sp(*q)).collect();
        if area(&pts) * self.wa <= 0.0 {
            pts[1..].reverse();
        }
        Poly { pts, tags: Vec::new() }
    }

    /// `boxUD(cx, cy, sx, sy, yaw)`: a plan box's extent on the face, `[u0, u1, d0, d1]`.
    pub fn box_ud(&self, cx: f64, cy: f64, sx: f64, sy: f64, yaw: f64) -> [f64; 4] {
        let (c, s) = ((yaw * D2R).cos(), (yaw * D2R).sin());
        let mut b = [f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY];
        for k in CORNERS {
            let q = self.ud([
                cx + k[0] * sx / HALF * c - k[1] * sy / HALF * s,
                cy + k[0] * sx / HALF * s + k[1] * sy / HALF * c,
            ]);
            b = [b[0].min(q[0]), b[1].max(q[0]), b[2].min(q[1]), b[3].max(q[1])];
        }
        b
    }
}

/// `onSeam(a, b)`: where the line from `a` through `b` leaves the circle of radius `s` about `r`.
pub fn on_seam(r: Pt, s: f64, a: Pt, b: Pt) -> Pt {
    let (dx, dy, ox, oy) = (b[0] - a[0], b[1] - a[1], a[0] - r[0], a[1] - r[1]);
    let aa = dx * dx + dy * dy;
    let bb = TWO * (ox * dx + oy * dy);
    let cc = ox * ox + oy * oy - s * s;
    lerp(a, b, (-bb + (bb * bb - FOUR * aa * cc).sqrt()) / (TWO * aa))
}

/// `cut(bx)`: the face box less every keep-out in `keeps`, peeled slab by slab axis by axis, dropping slivers.
pub fn cut(bx: FaceBox, keeps: &[FaceBox]) -> Vec<FaceBox> {
    let mut out = vec![bx];
    for k in keeps {
        let mut next = Vec::new();
        for b in &out {
            if k[0] >= b[1] || k[1] <= b[0] || k[2] >= b[3] || k[3] <= b[2] || k[4] >= b[5] || k[5] <= b[4] {
                next.push(*b);
                continue;
            }
            let mut r = *b;
            for a in [0, 2, 4] {
                if k[a] > r[a] {
                    let mut p = r;
                    p[a + 1] = k[a];
                    next.push(p);
                    r[a] = k[a];
                }
                if k[a + 1] < r[a + 1] {
                    let mut q = r;
                    q[a] = k[a + 1];
                    next.push(q);
                    r[a + 1] = k[a + 1];
                }
            }
        }
        out = next;
    }
    out.retain(|b| b[1] - b[0] > MIN_SIDE && b[3] - b[2] > MIN_SIDE && b[5] - b[4] > MIN_SIDE);
    out
}

/// `clip(P, nu, nd, c)`: the part of `p` where `u * nu + d * nd <= c` (an empty `p` stays empty).
pub fn clip(p: &[Pt], nu: f64, nd: f64, c: f64) -> Vec<Pt> {
    if p.is_empty() {
        return Vec::new();
    }
    let poly = Poly {
        pts: p.to_vec(),
        tags: Vec::new(),
    };
    clip_hp(&poly, nu * c, nd * c, nu, nd).pts
}

/// `hull(pts)`: the convex hull, Andrew's monotone chain as the study writes it.
pub fn hull(pts: &[Pt]) -> Vec<Pt> {
    let mut p = pts.to_vec();
    p.sort_by(|a, b| sign(a[0] - b[0]).then(sign(a[1] - b[1])));
    let cr = |o: Pt, a: Pt, b: Pt| (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    let chain = |order: &mut dyn Iterator<Item = Pt>| {
        let mut h: Vec<Pt> = Vec::new();
        for q in order {
            while h.len() > 1 && cr(h[h.len() - 2], h[h.len() - 1], q) <= 0.0 {
                h.pop();
            }
            h.push(q);
        }
        h.pop();
        h
    };
    let mut lower = chain(&mut p.iter().copied());
    let upper = chain(&mut p.iter().rev().copied());
    lower.extend(upper);
    lower
}

/// A JS comparator's result as an ordering: below zero first, above zero after, zero or NaN a tie.
pub fn sign(x: f64) -> Ordering {
    if x < 0.0 {
        Ordering::Less
    } else if x > 0.0 {
        Ordering::Greater
    } else {
        Ordering::Equal
    }
}

/// The plan length of `a` to `b` (`Math.hypot`).
pub fn dist(a: Pt, b: Pt) -> f64 {
    js_hypot(&[b[0] - a[0], b[1] - a[1]])
}

/// A drawn face box, as `put` draws each piece left by [`cut`].
pub fn centre_size(b: &FaceBox) -> ([f64; 3], [f64; 3]) {
    (
        [(b[0] + b[1]) / HALF, (b[2] + b[3]) / HALF, (b[4] + b[5]) / HALF],
        [b[1] - b[0], b[3] - b[2], b[5] - b[4]],
    )
}
