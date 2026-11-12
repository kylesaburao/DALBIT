//! What stands in a piece's way on an eave: the rows of other finishes and the stops' reserved volumes near a
//! [`Lane`], each by its extent in the lane's frame, and the clear stretch across the eave between them
//! ([`Blockers::free`]). The extents are boxes in the frame, so a turned or round row keeps a little more than it
//! fills: a piece is never laid where one might stand.

use geom::Vec3;
use seoul_core::finishes::FinishKey;

use super::eave::Lane;
use super::rows::{AXES, axes, sizes};
use crate::game::DetailInputs;
use crate::lower::limits::EPS;

/// The gap a piece keeps from what stands by it, studs, measured level: along and across the eave and up, from every
/// row of another finish (a played lip or line among them) and from a stop's volume. On the steepest sweep a piece's
/// tilted end is then still half a stud off a row, measured square to it.
pub const CLEAR: f64 = 0.6;
/// A box's corners.
const CORNERS: u32 = 8;
/// Half.
const HALF: f64 = 0.5;

/// An extent along each of the frame's `x`, `y` and `z`.
type Extent = [[f64; 2]; AXES];

/// The extent of points.
fn extent(points: impl Iterator<Item = Vec3>) -> Extent {
    let mut out = [[f64::INFINITY, f64::NEG_INFINITY]; AXES];
    for p in points {
        for (k, v) in [p.x, p.y, p.z].into_iter().enumerate() {
            out[k] = [out[k][0].min(v), out[k][1].max(v)];
        }
    }
    out
}

/// Whether two stretches overlap by more than rounding.
fn meet(a: [f64; 2], b: [f64; 2]) -> bool {
    a[0] < b[1] - EPS && b[0] < a[1] - EPS
}

/// What stands near one lane.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Blockers {
    /// Each blocker's extent in the lane's frame.
    extents: Vec<Extent>,
}

impl Blockers {
    /// The inputs' fixed rows of a finish other than `host` (the eave's own, which a piece may touch) and the stops'
    /// volumes that reach within [`CLEAR`] of `within` in `lane`'s frame.
    pub fn near(inputs: &DetailInputs<'_>, lane: &Lane, host: &FinishKey, within: Extent) -> Self {
        let reaches = |e: &Extent| (0..AXES).all(|k| meet(e[k], [within[k][0] - CLEAR, within[k][1] + CLEAR]));
        let rows = inputs.fixed.iter().filter(|r| r.finish != *host).map(|r| {
            let (ax, size) = (axes(r), sizes(r));
            extent((0..CORNERS).map(|i| {
                let corner = (0..AXES).fold(r.centre, |p, k| {
                    let side = if i >> k & 1 == 1 { HALF } else { -HALF };
                    p + ax[k] * (size[k] * side)
                });
                lane.local(corner)
            }))
        });
        let stops = inputs
            .stops
            .iter()
            .map(|s| extent(s.poly.iter().flat_map(|p| s.z.map(|z| lane.local(p.at_z(z))))));
        Self {
            extents: rows.chain(stops).filter(reaches).collect(),
        }
    }

    /// The longest stretch of `y` (across the eave) a piece filling `x` (along it) and `z` (up) can take and stay
    /// [`CLEAR`] of every blocker: `[y0, y1]`, or `None` when there is none.
    pub fn free(&self, x: [f64; 2], y: [f64; 2], z: [f64; 2]) -> Option<[f64; 2]> {
        let grown = |v: [f64; 2]| [v[0] - CLEAR, v[1] + CLEAR];
        let (x, z) = (grown(x), grown(z));
        let mut taken: Vec<[f64; 2]> = self
            .extents
            .iter()
            .filter(|e| meet(e[0], x) && meet(e[2], z) && meet(grown(e[1]), y))
            .map(|e| grown(e[1]))
            .collect();
        taken.sort_by(|a, b| a[0].total_cmp(&b[0]));
        let mut best: Option<[f64; 2]> = None;
        let mut keep = |gap: [f64; 2]| {
            if gap[1] - gap[0] > best.map_or(EPS, |b| b[1] - b[0]) {
                best = Some(gap);
            }
        };
        let mut from = y[0];
        for [lo, hi] in taken {
            keep([from, lo.min(y[1])]);
            from = from.max(hi);
        }
        keep([from, y[1]]);
        best
    }
}
