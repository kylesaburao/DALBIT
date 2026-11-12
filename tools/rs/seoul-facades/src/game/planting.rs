//! L4: the trees and plants that replace the study's blobs (the plan's section 6 item 2): the terrace and plant-floor
//! trees, SKY GATE park's pines, maples, bamboo, azaleas and rocks (the Sky Garden's own plants, item 14), and the
//! terraces' umbrellas.
//!
//! [`plants`] gives every blob of a tower to exactly one plant (its kind from the lowering's
//! [`crate::lower::blob_object`], a pine's pads and a maple's clumps grouped on their park trunk), [`shapes`] builds
//! each plant's parts in the study's frame, and [`planting`] places them by the tower's [`Placement`] as game rows,
//! each plant's rows in the element of its first blob.
//!
//! Parts per object (Balls, Blocks and Cylinders):
//!
//! | Object | Parts | Of what |
//! |---|---|---|
//! | `tree()` tree | 8 | trunk, two limbs, four lobes and a crown Ball (the plan's section 6 item 2) |
//! | pine pad | 4 (3 on its trunk) | three stacked Cylinders (the Sky Garden's pad) and a branch |
//! | maple clump | 4 (3 on its trunk) | three stacked Blocks and a twig |
//! | bamboo crown | 3 | three stacked Blocks |
//! | azalea | 3 | three stacked Cylinders (the Sky Garden's azalea) |
//! | rock | 2 | a base and a cap block |
//! | umbrella | 4 | two canopy discs and two ribs (the plan's section 6 item 2) |
//!
//! Flags: a `tree()` trunk and a rock collide (players walk the terraces and the park); leaves, limbs, branches,
//! twigs, the canopy and ribs don't. Every part casts a shadow, as the study's blobs do. Finishes are the plan's
//! section 12 keys ([`finish`]); every part is locked by the run (brief 64 item 22).
//!
//! Errors are the lowering's ([`crate::lower::LowerError`], as [`crate::FacadeError::Lower`]): an unmapped blob, a foliage blob that isn't round across
//! the ground, or a part outside the part limits.

pub mod plants;
pub mod shapes;

use seoul_core::finishes::FinishKey;

use crate::Result;
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::solid::Solid;
use crate::lower::{LowerError, PartRow, Placement};
use crate::names::{ElementId, Mat};
use crate::study::{PieceTag, Tower};
use plants::{Plant, PlantKind};
use shapes::{Piece, Role};

/// The planting's finish keys (the plan's section 12, `Kit.SeoulTowers.Finish`).
pub mod finish {
    /// `green`: a `tree()` canopy, a green maple's clumps and the green azaleas.
    pub const LEAF: &str = "K:SeoulTowers.TowerLeaf";
    /// `pine`.
    pub const PINE: &str = "K:SeoulTowers.TowerPine";
    /// `maple`.
    pub const MAPLE: &str = "K:SeoulTowers.TowerMaple";
    /// `bamboo`.
    pub const BAMBOO: &str = "K:SeoulTowers.TowerBamboo";
    /// `azalea`.
    pub const AZALEA: &str = "K:SeoulTowers.TowerAzalea";
    /// `trunk`: a `tree()` trunk and limbs, a pine's branches and a maple's twigs.
    pub const TRUNK: &str = "K:SeoulTowers.TowerTrunk";
    /// `rock`.
    pub const ROCK: &str = "K:SeoulTowers.TowerRock";
    /// `canopy`: an umbrella's canopy.
    pub const CANOPY: &str = "K:SeoulTowers.TowerCanopy";
    /// `dark`, the umbrella's pole: its ribs.
    pub const STEEL: &str = "K:SeoulTowers.TowerSteel";
}

/// One tower's plants as game rows: every blob replaced once, each plant's rows in the element `element_of` gives its
/// first blob, in plan space by `place`.
pub fn planting(t: &Tower, place: &Placement, element_of: &dyn Fn(&PieceTag) -> ElementId) -> Result<GameOut> {
    let mut out = GameOut::default();
    for plant in plants::plants(t)? {
        let first = plant_tag(&plant)?;
        let rows = out.rows.entry(element_of(&first)).or_default();
        for piece in shapes::pieces(&plant)? {
            rows.push(row(&piece, plant.kind, place)?);
        }
    }
    Ok(out)
}

/// A part's finish key: wood is trunk, a rib the pole's steel, and a mass its blob material's; `None` for a mass of a
/// material no plant has.
pub fn finish_key(role: Role, mat: Mat) -> Option<&'static str> {
    match role {
        Role::Trunk | Role::Limb => Some(finish::TRUNK),
        Role::Rib => Some(finish::STEEL),
        Role::Mass => match mat {
            Mat::Green => Some(finish::LEAF),
            Mat::Pine => Some(finish::PINE),
            Mat::Maple => Some(finish::MAPLE),
            Mat::Bamboo => Some(finish::BAMBOO),
            Mat::Azalea => Some(finish::AZALEA),
            Mat::Rock => Some(finish::ROCK),
            Mat::Canopy => Some(finish::CANOPY),
            _ => None,
        },
    }
}

/// The tag of a plant's first blob (every plant has one).
fn plant_tag(plant: &Plant) -> Result<PieceTag> {
    plant.masses.first().map(|m| m.tag).ok_or_else(|| {
        LowerError::Count {
            what: "a plant's blobs",
            stage1: 1,
            mapped: 0,
        }
        .into()
    })
}

/// One piece placed as a game row.
fn row(piece: &Piece, kind: PlantKind, place: &Placement) -> Result<GameRow> {
    let solid = Solid {
        shape: piece.shape,
        centre: place.point(piece.centre.to_array()),
        axes: piece.axes.map(|a| place.vector(a.to_array())),
        size: piece.size,
    };
    let tag = piece.mass.tag;
    let finish = finish_key(piece.role, piece.mass.mat)
        .and_then(|key| FinishKey::parse(key).ok())
        .ok_or(LowerError::Unmapped {
            tag,
            why: "a planting part with no finish key",
        })?;
    let collide = match piece.role {
        Role::Trunk => true,
        Role::Mass => kind == PlantKind::Rock,
        Role::Limb | Role::Rib => false,
    };
    Ok(GameRow {
        part: PartRow::of(&solid, &finish, tag)?,
        flags: RowFlags {
            collide,
            seat: false,
            shadow: true,
        },
        name: None,
    })
}
