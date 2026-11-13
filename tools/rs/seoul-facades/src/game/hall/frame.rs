//! The hall table's frame to the plan: J's frame, the facade table's (the `frame` text of both tables is one), so a
//! point or direction goes to the plan through `game::junction::frame` ([`point`], [`vector`]) and `lower::place`.
//!
//! A piece's solid ([`solid`]) is the table's axes so turned: a box's along its yaw (`(cos yaw, 0, sin yaw)`, turning
//! +x toward +z), up, and across; no hall piece leans. An upright cylinder lies along its solid's first axis, up
//! (Roblox's Cylinder), its size its height then its diameter twice. A part made in J's frame by the crate's
//! constructors (a [`Local`], a planting piece) is placed by [`local`].

use geom::Vec3;
use seoul_core::rows::Shape;

use super::table::Piece;
use crate::game::junction::frame::{point, vector};
use crate::game::junction::keys::PieceShape;
use crate::game::park::solids::Local;
use crate::lower::Placement;
use crate::lower::solid::Solid;

/// The table's sizes: a box's along, up and across; an upright cylinder's diameter, height, diameter.
const UP: usize = 1;
/// A cylinder's diameter in the table's sizes.
const DIAMETER: usize = 0;
/// Up, J's frame.
pub const J_UP: [f64; 3] = [0.0, 1.0, 0.0];

/// The piece's along, up and across axes in J's frame (module doc).
#[must_use]
pub fn axes(piece: &Piece) -> [Vec3; 3] {
    let (s, c) = piece.yaw.to_radians().sin_cos();
    [Vec3::new(c, 0.0, s), Vec3::Y, Vec3::new(-s, 0.0, c)]
}

/// The piece as a part in J's frame: a box along its axes, or an upright cylinder along up.
#[must_use]
pub fn piece_local(piece: &Piece) -> Local {
    let [along, up, across] = axes(piece);
    let [x, y, z] = piece.centre;
    let centre = Vec3::new(x, y, z);
    let size = piece.size;
    match piece.shape {
        PieceShape::CylY => Local {
            shape: Shape::Cyl,
            centre,
            axes: [up, along, up.cross(along)],
            size: [size[UP], size[DIAMETER], size[DIAMETER]],
        },
        // The loader refuses a lying cylinder (`table::parse`), so every other row is a box.
        PieceShape::Box | PieceShape::CylN => Local {
            shape: Shape::Box,
            centre,
            axes: [along, up, across],
            size,
        },
    }
}

/// The piece's solid in plan space, placed by `place` (module doc).
#[must_use]
pub fn solid(place: &Placement, piece: &Piece) -> Solid {
    local(place, &piece_local(piece))
}

/// A part made in J's frame, in plan space.
#[must_use]
pub fn local(place: &Placement, l: &Local) -> Solid {
    Solid {
        shape: l.shape,
        centre: point(place, l.centre.to_array()),
        axes: l.axes.map(|a| vector(place, a.to_array())),
        size: l.size,
    }
}

/// Whether the part `l` (J's frame) holds the point `p`, on or inside it within `tol`: a box within its half sizes
/// along its axes, a Cylinder within its half length along its axis and its radius across it.
#[must_use]
pub fn holds(l: &Local, p: Vec3, tol: f64) -> bool {
    let d = p - l.centre;
    let along = |k: usize| d.dot(l.axes[k]).abs() <= l.size[k] / 2.0 + tol;
    match l.shape {
        Shape::Cyl => {
            let axial = d.dot(l.axes[0]);
            let radial = (d - l.axes[0] * axial).length();
            along(0) && radial <= l.size[1] / 2.0 + tol
        }
        _ => (0..3).all(along),
    }
}
