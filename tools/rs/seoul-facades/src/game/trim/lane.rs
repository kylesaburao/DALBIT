//! What stands in a piece's way on an eave: the rows of other finishes and the stops' reserved volumes near a
//! [`Lane`], each by its extent in the lane's frame, and the clear stretch across the eave between them
//! ([`Blockers::free`]). The extents are boxes in the frame, so a turned or round row keeps a little more than it
//! fills: a piece is never laid where one might stand. A piece already made is tested exactly ([`Blockers::clear_of`]):
//! by its solid's separation from each row's, so a turned row keeps only what it fills.

use geom::frame::{Frame, RowAngles};
use geom::sat::least_overlap;
use geom::solid::Polyhedron;
use geom::{Mat3, Vec3};
use seoul_core::finishes::FinishKey;

use super::eave::Lane;
use super::rows::{AXES, axes, sizes};
use crate::game::DetailInputs;
use crate::keep::peers::shaped;
use crate::lower::limits::EPS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;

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
    /// Each blocker's solid as the coplanar check reads it (`keep::peers::shaped`), a row's; `None` for a stop's
    /// volume, which [`Blockers::clear_of`] reads by its extent.
    solids: Vec<Option<Polyhedron>>,
}

impl Blockers {
    /// The inputs' fixed rows of a finish other than `host` (the eave's own, which a piece may touch) and the stops'
    /// volumes that reach within [`CLEAR`] of `within` in `lane`'s frame.
    pub fn near(inputs: &DetailInputs<'_>, lane: &Lane, host: &FinishKey, within: Extent) -> Self {
        let reaches = |e: &Extent| (0..AXES).all(|k| meet(e[k], [within[k][0] - CLEAR, within[k][1] + CLEAR]));
        let rows = inputs.fixed.iter().filter(|r| r.finish != *host).map(|r| {
            let (ax, size) = (axes(r), sizes(r));
            let e = extent((0..CORNERS).map(|i| {
                let corner = (0..AXES).fold(r.centre, |p, k| {
                    let side = if i >> k & 1 == 1 { HALF } else { -HALF };
                    p + ax[k] * (size[k] * side)
                });
                lane.local(corner)
            }));
            (e, Some(r))
        });
        let stops = inputs.stops.iter().map(|s| {
            (
                extent(s.poly.iter().flat_map(|p| s.z.map(|z| lane.local(p.at_z(z))))),
                None,
            )
        });
        let (extents, solids) = rows
            .chain(stops)
            .filter(|(e, _)| reaches(e))
            .map(|(e, r)| (e, r.and_then(solid_of)))
            .unzip();
        Self { extents, solids }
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

    /// Whether `piece`, in `lane`, stays [`CLEAR`] of every blocker: of a row by the solids' exact separation (their
    /// least overlap over the separating axes is at least [`CLEAR`] apart, so a turned row's box keeps nothing it
    /// doesn't fill), of a stop's volume by the extents, as [`Blockers::free`] reads them.
    pub fn clear_of(&self, piece: &Solid, lane: &Lane) -> bool {
        let Some(poly) = poly_of(piece) else {
            return false;
        };
        let at = extent(poly.vertices().iter().map(|p| lane.local(*p)));
        let grown = |v: [f64; 2]| [v[0] - CLEAR, v[1] + CLEAR];
        self.extents.iter().zip(&self.solids).all(|(e, solid)| {
            if !(0..AXES).all(|k| meet(grown(e[k]), at[k])) {
                return true;
            }
            solid
                .as_ref()
                .is_some_and(|s| least_overlap(&poly, s).is_some_and(|o| o.depth <= -CLEAR))
        })
    }
}

/// A row's solid as the coplanar check reads it.
fn solid_of(row: &&PartRow) -> Option<Polyhedron> {
    let [yaw, pitch, roll] = row.angles;
    let frame = Frame::from_row(row.centre, RowAngles { yaw, pitch, roll });
    shaped(row.shape, frame, [row.size.x, row.size.y, row.size.z])
        .ok()?
        .polyhedron()
        .ok()
}

/// A piece's solid as the coplanar check reads it.
fn poly_of(piece: &Solid) -> Option<Polyhedron> {
    let [u, v, w] = piece.axes;
    let frame = Frame {
        position: piece.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    shaped(piece.shape, frame, piece.size).ok()?.polyhedron().ok()
}
