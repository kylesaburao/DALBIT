//! The hall's trees and clumps that `planting`'s study constructors lay only from the study's blobs: the pine, the
//! zelkova, the maple (and the low maple) and the bamboo clump, each laid from one placement (`HALL.plants`: foot,
//! height `h` and spread `r`) as the accepted page draws it.
//!
//! **The drawing is the spec**: the page's planting stand-ins (`docs/detail-notes/66/hall-park.html` at a5971150b,
//! html lines 410 to 415), which the user accepted as the hall's look. Each module ports its kind's line: the drawn
//! trunk (three.js's `cylY`, 0.5 in radius, so a trunk's drawn scale is its diameter) and the drawn crowns (`sph`, 1 in
//! radius, so a crown's drawn scales are its semi-axes), with the page's constants, proportions and seeded draws.
//!
//! **What stands in for a drawn shape**, since the layers take boxes, upright and normal Cylinders and Balls only:
//!
//! - a drawn crown is an ellipsoid, which no part is (a Ball is round): it is `planting`'s lens of three stacked discs
//!   of the crown read as a study blob ([`crown`]), Cylinders for a pine's pad, Blocks for a maple's clump and a bamboo
//!   crown, as `planting::shapes` builds the Sky Garden's;
//! - a drawn trunk or culm is an upright Cylinder, as drawn;
//! - a zelkova's drawn main crown is `planting::tree`'s canopy of limbs, lobes, spurs and a crown Ball ([`zelkova`]).
//!
//! Each kind also gets the joins its row's parts count: a pad or a clump off its trunk takes `planting`'s branch or
//! twig, and a pine's top pad, which the drawing stands clear above the trunk's head, takes a leader ([`pine`]); a
//! culm takes `garden_fit`'s node rings ([`bamboo`]).
//!
//! [`rock`] fits a rock's base and skirt to its bed, and [`moss`] its moss pad.

pub mod bamboo;
pub mod maple;
pub mod moss;
pub mod pine;
pub mod rock;
#[cfg(test)]
mod tests;
pub mod zelkova;

use geom::Vec3;

use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Mass, Trunk};
use crate::game::planting::shapes::{Piece, Role};
use crate::game::planting::stems::pine_line;
use crate::names::Mat;
use crate::study::PieceTag;

/// What a part is to its kind's finishes and collision (`super::planting`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Part {
    /// Wood that may collide: a trunk, a culm.
    Trunk,
    /// Wood that never collides: a limb, a branch, a twig, a leader, a soil ring.
    Wood,
    /// The plant's own mass or green: a canopy, a pad, a clump, a crown, a node ring.
    Mass,
    /// A moss pad.
    Moss,
}

/// One part of a placement as a constructor makes it, J's frame.
pub type Made = (Part, Local, DetailLayer);

/// A constructor's piece as a part in J's frame.
#[must_use]
pub fn local(p: &Piece) -> Local {
    Local {
        shape: p.shape,
        centre: p.centre,
        axes: p.axes,
        size: p.size,
    }
}

/// What a constructor's piece is to its kind.
#[must_use]
pub fn part_of(role: Role) -> Part {
    match role {
        Role::Trunk => Part::Trunk,
        Role::Limb | Role::Rib => Part::Wood,
        Role::Mass => Part::Mass,
    }
}

/// A drawn crown read as a study blob: centred at `centre`, `radius` across the ground and `half` up and down.
#[must_use]
pub fn crown(mat: Mat, centre: Vec3, radius: f64, half: f64, tag: PieceTag) -> Mass {
    Mass {
        mat,
        centre,
        semi: Vec3::new(radius, half, radius),
        tag,
    }
}

/// A drawn upright trunk standing on `foot`, `across` in diameter and `tall` high, as `planting` reads a park trunk: its
/// centre line upright on its axis (`stems::pine_line` leaning to its own axis), so a mass's branch or twig starts on
/// it.
#[must_use]
pub fn upright_trunk(foot: Vec3, across: f64, tall: f64) -> Trunk {
    let mut trunk = Trunk {
        axis: [foot.x, foot.z],
        span: [foot.y, foot.y + tall],
        half: across / 2.0,
        line: [Vec3::ZERO; 4],
    };
    trunk.line = pine_line(&trunk, trunk.axis);
    trunk
}
