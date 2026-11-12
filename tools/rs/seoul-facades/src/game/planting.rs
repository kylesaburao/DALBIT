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
//! [`planting_against`] places them against the rows already made (the lowered study, its lit rooms): every planting
//! part whose face would lie in the plane of a face of another finish, a lawn's top, a band's soffit, a trunk against
//! its canopy, a pine against a maple, steps that face back by `Kit.Detail.COPLANAR_SET` (`lower::set_back`'s rule:
//! the planting yields to the rows, and among its own parts the deeper yields), so it ships flush to the eye and out of
//! `towers.coplanar` ("No z-fighting").
//!
//! Flags: a `tree()` trunk and a rock collide (players walk the terraces and the park); leaves, limbs, branches,
//! twigs, the canopy and ribs don't. Every part casts a shadow, as the study's blobs do. Finishes are the plan's
//! section 12 keys ([`finish`]); every part is locked by the run (brief 64 item 22).
//!
//! **Pieces built properly** (brief 64 item 31.3.1): the park's study pieces `game::park` names
//! (`park::REBUILT_SITES`) ship as no lowered rows, and their replacements enter here, each in its study piece's own
//! element with that piece's finish and flags (`elements::classify::flags`): the pines' leaning trunks and the leaning
//! culms ([`stems`]), the shaped stepping stones (`park::stones`) and the jeongja's posts and roof (`park::jeongja`).
//!
//! Errors are the lowering's ([`crate::lower::LowerError`], as [`crate::FacadeError::Lower`]): an unmapped blob, a foliage blob that isn't round across
//! the ground, or a part outside the part limits.

pub mod plants;
pub mod shapes;
pub mod stems;

use seoul_core::finishes::FinishKey;

use crate::Result;
use crate::game::elements::classify;
use crate::game::park::{jeongja, park_boxes, rebuilt_tags, stones};
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::finish::finish as lower_finish;
use crate::lower::set_back::set_back_against;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, LowerError, PartRow, Placed, Placement};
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
    rows_of(placed(t, place, element_of)?)
}

/// [`planting`] placed against the rows `fixed` (the module doc): each planting face in the plane of another finish's
/// face steps back by the set at `coplanar`.
pub fn planting_against(
    t: &Tower,
    place: &Placement,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
    fixed: &[&PartRow],
    coplanar: Coplanar,
) -> Result<GameOut> {
    let mut parts = placed(t, place, element_of)?;
    let mut solids: Vec<Placed> = parts.iter().map(|(p, _)| p.clone()).collect();
    set_back_against(&mut solids, fixed, coplanar)?;
    for ((p, _), stepped) in parts.iter_mut().zip(solids) {
        *p = stepped;
    }
    rows_of(parts)
}

/// Every planting part of `t` placed, in plant and piece order, with its flags.
fn placed(
    t: &Tower,
    place: &Placement,
    element_of: &dyn Fn(&PieceTag) -> ElementId,
) -> Result<Vec<(Placed, RowFlags)>> {
    let mut out = Vec::new();
    let all = plants::plants(t)?;
    for plant in &all {
        let element = element_of(&plant_tag(plant)?);
        for piece in shapes::pieces(plant)? {
            out.push(part(&piece, plant.kind, place, element)?);
        }
    }
    let stems = stems::stems(t, &all).into_iter().map(|s| (s.part, s.tag, s.mat));
    let boxes = park_boxes(t);
    let stones = stones::stones(&boxes);
    let jeongja = jeongja::jeongja(t).into_iter().map(|r| (r.part, r.tag, r.mat));
    let rebuilt: Vec<_> = stems.chain(stones).chain(jeongja).collect();
    // Every site the lowering leaves out has its replacement here: a replaced piece is never just dropped.
    if let Some(tag) = rebuilt_tags(t)
        .into_iter()
        .find(|tag| !rebuilt.iter().any(|(_, made, _)| made.site == tag.site))
    {
        return Err(LowerError::Unmapped {
            tag,
            why: "a park piece the lowering leaves out that nothing rebuilds",
        }
        .into());
    }
    for (local, tag, mat) in rebuilt {
        out.push((
            Placed {
                element: element_of(&tag),
                solid: local.placed(place),
                finish: lower_finish(mat, place.tower),
                tag,
            },
            classify::flags(&tag, mat)?,
        ));
    }
    Ok(out)
}

/// The placed parts as game rows, each element's in order.
fn rows_of(parts: Vec<(Placed, RowFlags)>) -> Result<GameOut> {
    let mut out = GameOut::default();
    for (p, flags) in parts {
        out.rows.entry(p.element).or_default().push(GameRow {
            part: PartRow::of(&p.solid, &p.finish, p.tag)?,
            flags,
            name: None,
        });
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

/// One piece placed in `element`, with its flags.
fn part(piece: &Piece, kind: PlantKind, place: &Placement, element: ElementId) -> Result<(Placed, RowFlags)> {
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
    Ok((
        Placed {
            element,
            solid,
            finish,
            tag,
        },
        RowFlags {
            collide,
            seat: false,
            shadow: true,
        },
    ))
}
