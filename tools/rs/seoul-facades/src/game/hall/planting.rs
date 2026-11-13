//! The hall's planting (`docs/detail-notes/66/hall-park.md` section 7): each placement of the table (`HALL.plants`:
//! kind, element, foot, height `h` and spread `r`) built through the crate's constructor its kind's row names
//! (`plantKinds[kind].as`), scaled from the placement, with the parts that row counts. Which kinds are built is
//! [`super::status::plant_status`]'s.
//!
//! A placement is read as its plant's mass: round across the ground, `r` its radius there, standing on its foot and
//! reaching `h` over it, as each constructor reads a study blob ([`mass`]):
//!
//! - **Lens** (an azalea): `planting`'s three discs of the mass from the foot to `h`.
//! - **Shrub** (a hedge shrub, a fern): `garden_fit`'s three stacked discs, `r` across at the foot and `h` high.
//! - **Rock**: `planting`'s rock of two and `rock_extras`' two more, its base on the foot and its cap's top at `h`, the
//!   base and the skirt kept off its bed's edge stones ([`super::plants::rock`]: the base cut back to them, the skirt
//!   moved off them and, where it must be, made smaller within the rock's margin), and `garden_fit`'s moss pad round its foot ([`MOSS_ROCK`] of its spread) fitted to its bed ([`super::plants::moss`]):
//!   inside the bed it stands in, off the bed's edge stones and short of every other rock, moved the least way off the
//!   foot where it can't be centred there, and none where that leaves it narrower than the rock's base, as
//!   `garden_fit`'s rocks are.
//! - **Tree** (a zelkova): `planting::tree` and `tree_extras` on a canopy `r` in radius whose trunk's foot is the
//!   placement's and whose top is at `h`, with `garden_fit`'s soil ring and one understorey shrub of the canopy's green,
//!   turned round the trunk by a turn drawn from the placement's row ([`SHRUB_SEED`] plus the row), so the build is
//!   the same each run.
//! - **Pine**, **Maple** (a maple or a low maple) and **Bamboo**: the page's own drawing of the kind, ported part for
//!   part ([`super::plants`]): its trunk or culms and its crowns as `planting`'s pads, clumps and crowns, with their
//!   branches, twigs, leader and node rings.
//!
//! Finishes are the kind's row's entries (`plantKinds[kind].finish`) in its order: a tree's, a pine's or a maple's wood
//! then its green, a rock's stone then its moss, any other kind's one. What collides is the row's `collide`: every
//! part, none, a tree's trunk or a clump's culms. Every part casts a shadow, as `planting`'s do. Layers are
//! `garden_fit`'s for the same parts: a flowering shrub [`DetailLayer::Bloom`], a green one [`DetailLayer::Shrub`], a
//! tree's, a rock's and the drawn kinds' pieces, soil and moss [`DetailLayer::Planting`] (a node ring too: the hall's
//! ranking has no `NodeRing`).

use std::f64::consts::TAU;

use geom::Vec3;

use super::keys::PlantKind as HallPlantKind;
use super::plants::{Made, Part, bamboo, local, maple, moss, part_of, pine, rock as rock_fit};
use super::status::{PlantBuild, PlantStatus, plant_status};
use super::table::{HallTable, Plant, data};
use crate::game::garden_fit::plants::{MOSS_ROCK, SHRUB_SEED, moss_pad, shrub_discs, soil_ring, understorey_discs};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Mass, Plant as Planting, PlantKind};
use crate::game::planting::shapes::{
    ROCK_RISE, ROCK_TALL, TREE_FOOT, ico_long, margin, pieces, rock_extras, tree_extras,
};
use crate::lower::Coplanar;
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::rng::Lcg;
use crate::{FacadeError, Result};

/// A shrub's sizes are the placement's own: its spread and height at a scale of one.
const UNSCALED: f64 = 1.0;
/// A kind's `collide`: every part collides.
pub const COLLIDE_ALL: &str = "yes";
/// None collides.
pub const COLLIDE_NONE: &str = "no";
/// Only a tree's trunk collides.
pub const COLLIDE_TRUNK: &str = "trunk";
/// Only a clump's culms collide.
pub const COLLIDE_CULMS: &str = "culms";

/// One part of a placement, J's frame.
#[derive(Clone, Debug, PartialEq)]
pub struct PlantPart {
    /// Its placement's row in [`HallTable::plants`].
    pub row: usize,
    /// The part.
    pub local: Local,
    /// Its `Kit.SeoulTowers.Finish` entry.
    pub entry: String,
    /// Its layer.
    pub layer: DetailLayer,
    /// Whether it collides.
    pub collide: bool,
}

/// The parts of every placement whose kind is built, in the table's order, each tagged `tag`, fitted by the coplanar
/// values `coplanar`.
pub fn planting(t: &HallTable, tag: PieceTag, coplanar: Coplanar) -> Result<Vec<PlantPart>> {
    let mut out = Vec::new();
    for (row, plant) in t.plants.iter().enumerate() {
        out.extend(placement(t, row, plant, tag, coplanar)?);
    }
    Ok(out)
}

/// One placement's parts; none for a kind that waits. A bed's top holds a rock's foot within `coplanar.tol`, and a
/// rock's skirt stands `coplanar.set` off its bed's edge stones ([`rock_fit`]).
pub fn placement(
    t: &HallTable,
    row: usize,
    plant: &Plant,
    tag: PieceTag,
    coplanar: Coplanar,
) -> Result<Vec<PlantPart>> {
    let PlantStatus::Built(build) = plant_status(plant.kind) else {
        return Ok(Vec::new());
    };
    let kind = t.plant_kind(plant.kind)?;
    let entries = kind.finishes();
    let wood_and_green = matches!(build, PlantBuild::Tree | PlantBuild::Pine | PlantBuild::Maple);
    let want = match build {
        PlantBuild::Lens | PlantBuild::Shrub | PlantBuild::Bamboo => 1,
        PlantBuild::Rock | PlantBuild::Tree | PlantBuild::Pine | PlantBuild::Maple => 2,
    };
    if entries.len() != want {
        return Err(data(format!(
            "{}'s finishes {}: {want} wanted",
            plant.kind, kind.finish
        )));
    }
    let made: Vec<Made> = match build {
        PlantBuild::Lens => lens(plant, tag)?,
        PlantBuild::Shrub => shrub(plant),
        PlantBuild::Rock => rock(t, row, plant, tag, coplanar)?,
        PlantBuild::Tree => tree(row, plant, tag)?,
        PlantBuild::Pine => pine::pine(plant, tag)?,
        PlantBuild::Maple => maple::maple(plant, tag)?,
        PlantBuild::Bamboo => bamboo::clump(plant, &mut bamboo::draws(t, row), tag)?,
    };
    made.into_iter()
        .map(|(part, local, layer)| {
            let entry = match part {
                Part::Trunk | Part::Wood => entries[0],
                Part::Mass if wood_and_green => entries[1],
                Part::Mass => entries[0],
                Part::Moss => entries[1],
            };
            let collide = match kind.collide.as_str() {
                COLLIDE_ALL => true,
                COLLIDE_NONE => false,
                COLLIDE_TRUNK | COLLIDE_CULMS => part == Part::Trunk,
                other => return Err(data(format!("{}'s collide {other}", plant.kind))),
            };
            Ok(PlantPart {
                row,
                local,
                entry: entry.to_owned(),
                layer,
                collide,
            })
        })
        .collect()
}

/// The placement's mass (module doc): centred `rise` of its height `semi_y` over the foot, `r` in radius across.
fn mass(plant: &Plant, mat: Mat, rise: f64, semi_y: f64, tag: PieceTag) -> Mass {
    let [x, y, z] = plant.at;
    Mass {
        mat,
        centre: Vec3::new(x, y + rise, z),
        semi: Vec3::new(plant.r, semi_y, plant.r),
        tag,
    }
}

/// An azalea: `planting`'s lens of the mass from the foot to `h`.
fn lens(plant: &Plant, tag: PieceTag) -> Result<Vec<Made>> {
    let half = plant.h / 2.0;
    let m = mass(plant, Mat::Azalea, half, half, tag);
    let made = pieces(&Planting {
        kind: PlantKind::Azalea,
        masses: vec![m],
        trunk: None,
    })?;
    Ok(made
        .iter()
        .map(|p| (Part::Mass, local(p), DetailLayer::Bloom))
        .collect())
}

/// A hedge shrub or a fern: `garden_fit`'s shrub of three discs.
fn shrub(plant: &Plant) -> Vec<Made> {
    let [x, y, z] = plant.at;
    shrub_discs(Vec3::new(x, y, z), [plant.r, plant.h], UNSCALED)
        .into_iter()
        .map(|d| (Part::Mass, d, DetailLayer::Shrub))
        .collect()
}

/// Why [`rock_masses`] fails: `planting` and `rock_extras` made other than a rock's base, cap, skirt and crest.
pub const ROCK_PARTS: &str = "a rock's constructors made other than its base, cap, skirt and crest";

/// A rock's mass as `planting` and `rock_extras` make it, before its fit to its bed: its base, cap, skirt and crest.
pub(super) fn rock_masses(plant: &Plant, tag: PieceTag) -> Result<[Local; 4]> {
    // The base stands `ROCK_RISE / ROCK_TALL` of the semi-axis under the centre; the cap reaches `ico_long` of it.
    let foot = ROCK_RISE / ROCK_TALL;
    let semi_y = plant.h / (foot + ico_long());
    let m = mass(plant, Mat::Rock, foot * semi_y, semi_y, tag);
    let rock = Planting {
        kind: PlantKind::Rock,
        masses: vec![m],
        trunk: None,
    };
    let parts: Vec<Local> = pieces(&rock)?.iter().chain(&rock_extras(&m)).map(local).collect();
    parts.try_into().map_err(|_| FacadeError::Junction(ROCK_PARTS))
}

/// A rock: `planting`'s two and `rock_extras`' two, the base and the skirt fitted to its bed, and its moss pad (module
/// doc).
fn rock(t: &HallTable, row: usize, plant: &Plant, tag: PieceTag, coplanar: Coplanar) -> Result<Vec<Made>> {
    let tol = coplanar.tol;
    let [base, cap, skirt, crest] = rock_masses(plant, tag)?;
    let (base, skirt) = rock_fit::fit(t, plant, &base, &skirt, coplanar)?;
    let mut made: Vec<Made> = [base, cap, skirt, crest]
        .into_iter()
        .map(|p| (Part::Mass, p, DetailLayer::Planting))
        .collect();
    let [x, _, z] = plant.at;
    let others = t
        .plants
        .iter()
        .enumerate()
        .filter(|(k, p)| *k != row && p.kind == HallPlantKind::Rock)
        .map(|(_, p)| (p.at[0] - x).hypot(p.at[2] - z) - (1.0 + margin(PlantKind::Rock)) * p.r)
        .fold(f64::INFINITY, f64::min);
    if let Some(pad) = moss::fit(t, plant, MOSS_ROCK * plant.r, others, ico_long() * plant.r, tol) {
        made.push((Part::Moss, moss_pad(pad.centre, pad.radius), DetailLayer::Planting));
    }
    Ok(made)
}

/// A zelkova: `planting::tree` and `tree_extras`, its soil ring and understorey shrub (module doc).
fn tree(row: usize, plant: &Plant, tag: PieceTag) -> Result<Vec<Made>> {
    let a = plant.r;
    let rise = TREE_FOOT * a;
    let m = mass(plant, Mat::Green, rise, plant.h - rise, tag);
    let tree = Planting {
        kind: PlantKind::Tree,
        masses: vec![m],
        trunk: None,
    };
    let mut made: Vec<Made> = pieces(&tree)?
        .iter()
        .chain(&tree_extras(&m)?)
        .map(|p| (part_of(p.role), local(p), DetailLayer::Planting))
        .collect();
    let [x, y, z] = plant.at;
    let foot = Vec3::new(x, y, z);
    made.push((Part::Wood, soil_ring(foot, a), DetailLayer::Planting));
    let seed = SHRUB_SEED.wrapping_add(u32::try_from(row).unwrap_or(u32::MAX));
    let turn = Lcg(seed).rnd() * TAU;
    made.extend(
        understorey_discs(a, foot, turn)
            .into_iter()
            .map(|d| (Part::Mass, d, DetailLayer::Shrub)),
    );
    Ok(made)
}
