//! The hall's keep-outs (`HALL.keep`, `docs/detail-notes/66/hall-park.md` section 9), reserved before anything is
//! placed (`docs/ops/rules.md` "Construction architecture" point 1): MOONLIGHT's plate, gust-room's steps, the 2.0 round
//! the plate, the promenade, the bridges and their headroom, and the tower with the walk round its foot.
//!
//! The table was drawn against them, so every part a built class makes clears the keep-outs it reads by construction;
//! [`clear`] is the assertion that says so, an error that should never fire ([`IN_KEEP_OUT`]), never a search for
//! where to move a part. What reads what is the note's table ([`reads`]): the plate and gust-room's steps are read by
//! all; the floor, which runs into the 2.0 and under the promenade, reads only those; the corridor reads all but the
//! bridges it is, the tower all but its own two and the bridges it joins; the columns, the park's ground, seats and
//! fittings, the facade's sub-mullions and the planting read every one.
//!
//! A part is read in J's frame as the box of its axes and sizes (a Cylinder as its square prism, a Ball as its cube),
//! and enters a keep-out when the two overlap past the coplanar tolerance (`Kit.Detail.COPLANAR_TOL`) along each of the
//! keep-out's axes and the part's: faces that touch, to the table's rounding, are not in it.

use geom::Vec3;

use super::keys::KeepId;
use super::status::Package;
use super::table::Keep;
use crate::game::park::solids::Local;
use crate::{FacadeError, Result};

/// Why [`clear`] fails: a built part stands in a keep-out it reads.
pub const IN_KEEP_OUT: &str = "a part of the hall stands in a keep-out its class reads";

/// Who reads the keep-outs: a built class's package, or the planting.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reader {
    /// A built class's rows.
    Class(Package),
    /// A planting placement's parts.
    Planting,
}

/// Whether `reader` reads `keep` (module doc).
#[must_use]
pub fn reads(reader: Reader, keep: KeepId) -> bool {
    use KeepId as K;
    let theirs = matches!(keep, K::Plate | K::StepsW | K::StepsN);
    let lanes = matches!(keep, K::Gap | K::LaneW | K::LaneN | K::LaneE | K::LaneS);
    let bridges = matches!(keep, K::BridgeN | K::BridgeS);
    match reader {
        Reader::Class(Package::Floor) => theirs,
        Reader::Class(Package::Corridor) => !bridges,
        Reader::Class(Package::Tower) => theirs || lanes,
        Reader::Class(Package::Structure | Package::Facade | Package::Ground | Package::Seats | Package::Fittings)
        | Reader::Planting => true,
    }
}

/// The part `part` (J's frame) of `reader` clears every keep-out of `keep` it reads, within `tol`; else
/// [`IN_KEEP_OUT`].
pub fn clear(part: &Local, reader: Reader, keep: &[Keep], tol: f64) -> Result<()> {
    let corners = corners(part);
    for k in keep.iter().filter(|k| reads(reader, k.id)) {
        if enters(&corners, part, k, tol) {
            return Err(FacadeError::Junction(IN_KEEP_OUT));
        }
    }
    Ok(())
}

/// Whether the part whose corners are `corners` enters `k` past `tol` on every one of the six face axes.
fn enters(corners: &[Vec3; 8], part: &Local, k: &Keep, tol: f64) -> bool {
    let lo = Vec3::new(k.lo[0], k.lo[1], k.lo[2]);
    let hi = Vec3::new(k.hi[0], k.hi[1], k.hi[2]);
    let keep_corners = box_corners((lo + hi) * 0.5, [Vec3::X, Vec3::Y, Vec3::Z], (hi - lo).to_array());
    [Vec3::X, Vec3::Y, Vec3::Z]
        .into_iter()
        .chain(part.axes)
        .all(|axis| overlap(corners, &keep_corners, axis) > tol)
}

/// How far two point sets' spans along `axis` overlap (negative when apart).
fn overlap(a: &[Vec3; 8], b: &[Vec3; 8], axis: Vec3) -> f64 {
    let span = |pts: &[Vec3; 8]| {
        pts.iter()
            .map(|p| p.dot(axis))
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), d| (lo.min(d), hi.max(d)))
    };
    let ((a0, a1), (b0, b1)) = (span(a), span(b));
    a1.min(b1) - a0.max(b0)
}

/// A part's eight corners: the box of its axes and sizes.
fn corners(part: &Local) -> [Vec3; 8] {
    box_corners(part.centre, part.axes, part.size)
}

/// The corners of the box at `centre` with `axes` and `size`.
fn box_corners(centre: Vec3, axes: [Vec3; 3], size: [f64; 3]) -> [Vec3; 8] {
    let half = |k: usize, sign: bool| axes[k] * (if sign { size[k] } else { -size[k] } / 2.0);
    std::array::from_fn(|i| centre + half(0, i & 1 == 1) + half(1, i & 2 == 2) + half(2, i & 4 == 4))
}
