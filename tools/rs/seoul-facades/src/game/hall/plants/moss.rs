//! A rock's moss pad fitted to its bed: `garden_fit`'s pad (a square turned an eighth of a turn, `moss_pad`), read as
//! the circle round its corners so it fits at any turn of the bed. It is as large as the caller allows (its share of
//! the rock's spread, short of every other rock), inside the bed or lawn whose top holds the rock's foot and off that
//! element's edge stones. It is centred on the foot where it fits there, and otherwise moved the least way along the
//! bed's axes that lets it fit ([`fit`]); none where the largest that fits is narrower than `least`.

use geom::Vec3;

use crate::game::hall::keys::ClassId;
use crate::game::hall::table::{HallTable, Piece, Plant};

/// A fitted pad: its centre on the ground and the radius to its corners.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pad {
    /// Its centre, on the bed's top, J's frame.
    pub centre: Vec3,
    /// The radius to its corners.
    pub radius: f64,
}

/// A piece's frame across the ground: its centre (x, z) and its yaw's sine and cosine.
pub(super) struct Ground {
    at: [f64; 2],
    sin: f64,
    cos: f64,
}

impl Ground {
    /// The frame of `p`.
    pub(super) fn of(p: &Piece) -> Self {
        let (sin, cos) = p.yaw.to_radians().sin_cos();
        Self {
            at: [p.centre[0], p.centre[2]],
            sin,
            cos,
        }
    }

    /// The point (x, z) in the frame: along the piece's length, then across it.
    pub(super) fn local(&self, x: f64, z: f64) -> [f64; 2] {
        let (dx, dz) = (x - self.at[0], z - self.at[1]);
        [dx * self.cos + dz * self.sin, -dx * self.sin + dz * self.cos]
    }

    /// The frame's point (along, across) as (x, z).
    pub(super) fn world(&self, u: f64, w: f64) -> [f64; 2] {
        [
            self.at[0] + u * self.cos - w * self.sin,
            self.at[1] + u * self.sin + w * self.cos,
        ]
    }

    /// The frame's along and across directions, J's frame.
    pub(super) fn axes(&self) -> [Vec3; 2] {
        [Vec3::new(self.cos, 0.0, self.sin), Vec3::new(-self.sin, 0.0, self.cos)]
    }
}

/// The bed or lawn of the rock `plant`'s element whose top holds its foot within `tol`.
pub(super) fn bed<'a>(t: &'a HallTable, plant: &Plant, tol: f64) -> Option<&'a Piece> {
    let [x, y, z] = plant.at;
    t.pieces.iter().find(|p| {
        p.key == plant.key
            && matches!(p.class, ClassId::Moss | ClassId::Lawn)
            && (p.centre[1] + p.size[1] / 2.0 - y).abs() <= tol
            && gap(p, x, z) <= 0.0
    })
}

/// The edge stones of the rock `plant`'s element.
pub(super) fn edge_stones<'a>(t: &'a HallTable, plant: &Plant) -> Vec<&'a Piece> {
    t.pieces
        .iter()
        .filter(|p| p.key == plant.key && p.class == ClassId::BedEdge)
        .collect()
}

/// The distance across the ground from (x, z) to the footprint of `p`.
fn gap(p: &Piece, x: f64, z: f64) -> f64 {
    let [u, w] = Ground::of(p).local(x, z);
    let out = |along: f64, size: f64| (along.abs() - size / 2.0).max(0.0);
    out(u, p.size[0]).hypot(out(w, p.size[2]))
}

/// The footprint of `p` in `frame`: its low and high corner, along then across.
pub(super) fn bounds(p: &Piece, frame: &Ground) -> [[f64; 2]; 2] {
    let own = Ground::of(p);
    let (hu, hw) = (p.size[0] / 2.0, p.size[2] / 2.0);
    let mut lo = [f64::INFINITY; 2];
    let mut hi = [f64::NEG_INFINITY; 2];
    for (su, sw) in [(-1.0, -1.0), (-1.0, 1.0), (1.0, -1.0), (1.0, 1.0)] {
        let [x, z] = own.world(su * hu, sw * hw);
        for (k, v) in frame.local(x, z).into_iter().enumerate() {
            lo[k] = lo[k].min(v);
            hi[k] = hi[k].max(v);
        }
    }
    [lo, hi]
}

/// The pad of the rock `plant` (module doc), at most `want` in radius and `others` from the foot to its rim, none
/// narrower than `least`; the bed's top holds the foot within `tol`.
#[must_use]
pub fn fit(t: &HallTable, plant: &Plant, want: f64, others: f64, least: f64, tol: f64) -> Option<Pad> {
    let [x, y, z] = plant.at;
    let bed = bed(t, plant, tol)?;
    let frame = Ground::of(bed);
    let foot = frame.local(x, z);
    let mut lo = [-bed.size[0] / 2.0, -bed.size[2] / 2.0];
    let mut hi = [bed.size[0] / 2.0, bed.size[2] / 2.0];
    let edges = edge_stones(t, plant);
    for edge in &edges {
        let [elo, ehi] = bounds(edge, &frame);
        for k in 0..2 {
            // A stone across the foot's line along axis `k` bounds the pad that way.
            let other = 1 - k;
            if elo[other] > foot[other] || ehi[other] < foot[other] {
                continue;
            }
            if ehi[k] <= foot[k] {
                lo[k] = lo[k].max(ehi[k]);
            } else if elo[k] >= foot[k] {
                hi[k] = hi[k].min(elo[k]);
            }
        }
    }
    let span = ((hi[0] - lo[0]) / 2.0).min((hi[1] - lo[1]) / 2.0);
    let place = |r: f64| [0, 1].map(|k| foot[k].clamp(lo[k] + r, hi[k] - r));
    let mut radius = want.min(span);
    let mut at = place(radius);
    let moved = (at[0] - foot[0]).hypot(at[1] - foot[1]);
    if radius > others - moved {
        radius = others - moved;
        at = place(radius.max(0.0));
    }
    let [cx, cz] = frame.world(at[0], at[1]);
    let radius = edges.iter().map(|e| gap(e, cx, cz)).fold(radius, f64::min);
    (radius >= least).then_some(Pad {
        centre: Vec3::new(cx, y, cz),
        radius,
    })
}
