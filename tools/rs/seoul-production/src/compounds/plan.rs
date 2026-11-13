//! The compounds' plan geometry (`seoul_production_compounds.py:228-316`, and `seoul_production.py`'s `_unit`,
//! `_local`, `_world`, `_extent`, the same arithmetic): frames turned in plan, a box's local hole and the pieces and
//! top edges left round it, and evenly spaced stations. Each in the Python's float order; `math.hypot` and `math.dist`
//! are `geom::pymath`'s 3.12 forms ([`hypot_312`]), as the CPython that wrote the committed page computes them.

use geom::pymath::{hypot_312, radians};
use seoul_core::facts::peers::{RigBar, RigBox};

use crate::compounds::detail::EPS;

/// A plan frame: an origin and a yaw (degrees), u along the yaw and v across it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Turn {
    /// The origin's x.
    pub x: f64,
    /// The origin's y.
    pub y: f64,
    /// The yaw.
    pub yaw: f64,
}

impl Turn {
    /// A frame at (x, y) turned `yaw`.
    #[must_use]
    pub const fn new(x: f64, y: f64, yaw: f64) -> Self {
        Self { x, y, yaw }
    }

    /// `_to_local`: a plan point's (u, v).
    #[must_use]
    pub fn to_local(self, p: (f64, f64)) -> (f64, f64) {
        let (ux, uy) = unit(self.yaw);
        let (dx, dy) = (p.0 - self.x, p.1 - self.y);
        (dx * ux + dy * uy, -dx * uy + dy * ux)
    }

    /// `_to_plan`: a local (u, v) as a plan point.
    #[must_use]
    pub fn to_plan(self, u: f64, v: f64) -> (f64, f64) {
        let (ux, uy) = unit(self.yaw);
        (self.x + u * ux - v * uy, self.y + u * uy + v * ux)
    }
}

/// `_unit`: the unit along `deg`.
#[must_use]
pub fn unit(deg: f64) -> (f64, f64) {
    let t = radians(deg);
    (t.cos(), t.sin())
}

/// `_extent`: the half extent along `axis_deg` of a box turned `deg` with plan size (x, y).
#[must_use]
pub fn extent(size: [f64; 3], deg: f64, axis_deg: f64) -> f64 {
    let d = radians(axis_deg - deg);
    (size[0] / 2.0 * d.cos()).abs() + (size[1] / 2.0 * d.sin()).abs()
}

/// A local rectangle (u0, u1, v0, v1).
pub type Rect = [f64; 4];

/// `_frame`: a box's plan frame.
#[must_use]
pub fn frame(b: &RigBox) -> Turn {
    Turn::new(b.c.x, b.c.y, b.yaw)
}

/// `_top`.
#[must_use]
pub fn top(b: &RigBox) -> f64 {
    b.c.z + b.s.z / 2.0
}

/// `_bottom`.
#[must_use]
pub fn bottom(b: &RigBox) -> f64 {
    b.c.z - b.s.z / 2.0
}

/// `_box_corners`: a box's four plan corners.
#[must_use]
pub fn box_corners(b: &RigBox) -> Vec<(f64, f64)> {
    let f = frame(b);
    let mut out = Vec::with_capacity(4);
    for su in [-1.0, 1.0] {
        for sv in [-1.0, 1.0] {
            out.push(f.to_plan(su * b.s.x / 2.0, sv * b.s.y / 2.0));
        }
    }
    out
}

/// `_hole_in`: the local box of plan points in `b`'s frame, clipped to it; `None` when it misses.
#[must_use]
pub fn hole_in(b: &RigBox, points: &[(f64, f64)]) -> Option<Rect> {
    let f = frame(b);
    let (hu, hv) = (b.s.x / 2.0, b.s.y / 2.0);
    let loc: Vec<(f64, f64)> = points.iter().map(|&p| f.to_local(p)).collect();
    let fold = |pick: fn(&(f64, f64)) -> f64, low: bool| {
        loc.iter()
            .map(pick)
            .reduce(|a, b| if low { a.min(b) } else { a.max(b) })
            .unwrap_or(0.0)
    };
    let u0 = (-hu).max(fold(|q| q.0, true));
    let u1 = hu.min(fold(|q| q.0, false));
    let v0 = (-hv).max(fold(|q| q.1, true));
    let v1 = hv.min(fold(|q| q.1, false));
    if u1 - u0 <= EPS || v1 - v0 <= EPS {
        return None;
    }
    Some([u0, u1, v0, v1])
}

/// A local piece (cu, cv, su, sv).
pub type Piece = [f64; 4];

/// `_split`: the box less a local hole as pieces: the strips before and after the hole across its full width, then the
/// pieces either side of it; the whole box when there is no hole.
#[must_use]
pub fn split(b: &RigBox, hole: Option<Rect>) -> Vec<Piece> {
    let (hu, hv) = (b.s.x / 2.0, b.s.y / 2.0);
    let Some([u0, u1, v0, v1]) = hole else {
        return vec![[0.0, 0.0, b.s.x, b.s.y]];
    };
    let spans = [
        ((-hu, hu), (-hv, v0)),
        ((-hu, hu), (v1, hv)),
        ((-hu, u0), (v0, v1)),
        ((u1, hu), (v0, v1)),
    ];
    spans
        .into_iter()
        .filter(|((a0, a1), (b0, b1))| a1 - a0 > EPS && b1 - b0 > EPS)
        .map(|((a0, a1), (b0, b1))| [(a0 + a1) / 2.0, (b0 + b1) / 2.0, a1 - a0, b1 - b0])
        .collect()
}

/// A local top edge segment: its ends (u0, v0, u1, v1) and inward normal (nu, nv).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Edge {
    /// The ends.
    pub ends: [f64; 4],
    /// The inward normal.
    pub normal: (f64, f64),
}

/// `_edges`: the box's four top edges less where the hole meets them.
#[must_use]
pub fn edges(b: &RigBox, hole: Option<Rect>) -> Vec<Edge> {
    let (hu, hv) = (b.s.x / 2.0, b.s.y / 2.0);
    let sides = [
        (-hu, hu, -hv, (0.0, 1.0)),
        (-hu, hu, hv, (0.0, -1.0)),
        (-hv, hv, -hu, (1.0, 0.0)),
        (-hv, hv, hu, (-1.0, 0.0)),
    ];
    let mut out = Vec::new();
    for (lo, hi, at, n) in sides {
        let along_u = n.0 == 0.0;
        let cut = hole.and_then(|[u0, u1, v0, v1]| {
            let (h_lo, h_hi) = if along_u { (u0, u1) } else { (v0, v1) };
            let h_edge = if along_u { (v0, v1) } else { (u0, u1) };
            ((h_edge.0 - at).abs().min((h_edge.1 - at).abs()) <= EPS).then_some((h_lo, h_hi))
        });
        let segs = match cut {
            None => vec![(lo, hi)],
            Some((c0, c1)) => vec![(lo, c0), (c1, hi)],
        };
        for (a, b2) in segs {
            if b2 - a > EPS {
                let ends = if along_u { [a, at, b2, at] } else { [at, a, at, b2] };
                out.push(Edge { ends, normal: n });
            }
        }
    }
    out
}

/// `_stations`: evenly spaced points from `lo` to `hi`, both included, at most `pitch` apart.
#[must_use]
pub fn stations(lo: f64, hi: f64, pitch: f64) -> Vec<f64> {
    let count = ((hi - lo) / pitch - EPS).ceil().max(1.0);
    // A count of stations along a compound member: small and positive.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let n = count as u32;
    (0..=n).map(|i| lo + (hi - lo) * f64::from(i) / f64::from(n)).collect()
}

/// `_is_plumb`: a beam with no plan run.
#[must_use]
pub fn is_plumb(b: &RigBar) -> bool {
    hypot_312(b.b.x - b.a.x, b.b.y - b.a.y) <= EPS
}
