//! The junction table's frame to the plan: J's frame (x the plate's east, the study's block 2 local +x; z the plate's
//! south, block 2 local +z; y studs over the street; the origin on GUST's axis) is the study's turned back by block 2's
//! turn, so a table point's study point is `rot2([x, z], turn)` with y kept ([`JUNCTION_TURN_DEG`], the study's own
//! value), and `lower::place` takes the study's frame to the plan ([`Placement::point`]).
//!
//! A piece's solid ([`solid`]) is the table's axes so turned: a box's along its yaw (`(cos yaw, 0, sin yaw)`, turning
//! +x toward +z), up, and across (along x up, `(-sin yaw, 0, cos yaw)`), leaned about the across axis by its lean
//! (along becomes `along cos + up sin`, up `up cos - along sin`), as the artifact draws it. A cylinder lies along its
//! solid's first axis (Roblox's Cylinder, `seoul_core::rows::Shape::Cyl`): an upright one's is up, its size the
//! height then its diameter twice; a lying one's (`cylN`) is across, its size the length then its diameter twice.

use geom::Vec3;
use seoul_core::rows::Shape;

use super::keys::PieceShape;
use super::table::Piece;
use crate::lower::Placement;
use crate::lower::solid::Solid;
use crate::study::gust::JUNCTION_TURN_DEG;
use crate::study::poly::rot2;

/// The table's sizes: a box's along, up and across; an upright cylinder's diameter, height, diameter; a lying one's
/// diameter, diameter, length.
const UP: usize = 1;
const ACROSS: usize = 2;
/// A cylinder's diameter in the table's sizes.
const DIAMETER: usize = 0;

/// A point of J's frame in the study's frame.
#[must_use]
pub fn study_point(p: [f64; 3]) -> [f64; 3] {
    let [x, z] = rot2([p[0], p[2]], JUNCTION_TURN_DEG.to_radians());
    [x, p[1], z]
}

/// A point of J's frame in plan space.
#[must_use]
pub fn point(place: &Placement, p: [f64; 3]) -> Vec3 {
    place.point(study_point(p))
}

/// A direction of J's frame in plan space.
#[must_use]
pub fn vector(place: &Placement, v: [f64; 3]) -> Vec3 {
    place.vector(study_point(v))
}

/// The piece's along, up and across axes in J's frame (module doc).
#[must_use]
pub fn axes(piece: &Piece) -> [[f64; 3]; 3] {
    let (s, c) = piece.yaw.to_radians().sin_cos();
    let (along, up, across) = ([c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]);
    let (sl, cl) = piece.lean.to_radians().sin_cos();
    let mix = |a: [f64; 3], ka: f64, b: [f64; 3], kb: f64| [0, 1, 2].map(|i| a[i] * ka + b[i] * kb);
    [mix(along, cl, up, sl), mix(along, -sl, up, cl), across]
}

/// The piece's solid in plan space, placed by `place` (module doc).
#[must_use]
pub fn solid(place: &Placement, piece: &Piece) -> Solid {
    let [along, up, across] = axes(piece).map(|a| vector(place, a));
    let centre = point(place, piece.centre);
    let size = piece.size;
    let (shape, u, v, size) = match piece.shape {
        PieceShape::Box => (Shape::Box, along, up, size),
        PieceShape::CylY => (Shape::Cyl, up, along, [size[UP], size[DIAMETER], size[DIAMETER]]),
        PieceShape::CylN => (
            Shape::Cyl,
            across,
            along,
            [size[ACROSS], size[DIAMETER], size[DIAMETER]],
        ),
    };
    Solid {
        shape,
        centre,
        axes: [u, v, u.cross(v)],
        size,
    }
}
