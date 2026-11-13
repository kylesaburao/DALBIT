//! The hall's planting (`docs/detail-notes/66/hall-park.md` section 7): each placement of the table (`HALL.plants`:
//! kind, element, foot, height `h` and spread `r`) built through the crate's constructor its kind's row names
//! (`plantKinds[kind].as`), scaled from the placement, with the parts that row counts. The page draws the plants as
//! stand-ins; their place, height and spread are the spec, not the stand-ins' layout. Which kinds are built is
//! [`super::status::plant_status`]'s.
//!
//! A placement is read as its plant's mass: round across the ground, `r` its radius there, standing on its foot and
//! reaching `h` over it, as each constructor reads a study blob ([`mass`]):
//!
//! - **Lens** (an azalea): `planting`'s three discs of the mass from the foot to `h`.
//! - **Shrub** (a hedge shrub, a fern): `garden_fit`'s three stacked discs, `r` across at the foot and `h` high.
//! - **Rock**: `planting`'s rock of two and `rock_extras`' two more, its base on the foot and its cap's top at `h`, and
//!   `garden_fit`'s moss pad round its foot ([`MOSS_ROCK`] of its spread), held inside the bed it stands in and short
//!   of every other rock, and none where that leaves it narrower than the rock's base, as `garden_fit`'s rocks are.
//! - **Tree** (a zelkova): `planting::tree` and `tree_extras` on a canopy `r` in radius whose trunk's foot is the
//!   placement's and whose top is at `h`, with `garden_fit`'s soil ring and one understorey shrub of the canopy's green,
//!   turned round the trunk by a turn drawn from the placement's row ([`SHRUB_SEED`] plus the row), so the build is
//!   the same each run.
//!
//! Finishes are the kind's row's entries (`plantKinds[kind].finish`) in its order: a tree's wood then its green, a
//! rock's stone then its moss, any other kind's one. What collides is the row's `collide`: every part, none, or a
//! tree's trunk. Every part casts a shadow, as `planting`'s do. Layers are `garden_fit`'s for the same parts: a
//! flowering shrub [`DetailLayer::Bloom`], a green one [`DetailLayer::Shrub`], a tree's and a rock's pieces, soil and
//! moss [`DetailLayer::Planting`].

use std::f64::consts::TAU;

use geom::Vec3;

use super::keys::{ClassId, PlantKind as HallPlantKind};
use super::status::{PlantBuild, PlantStatus, plant_status};
use super::table::{HallTable, Plant, data};
use crate::Result;
use crate::game::garden_fit::plants::{MOSS_ROCK, SHRUB_SEED, moss_pad, shrub_discs, soil_ring, understorey_discs};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Mass, Plant as Planting, PlantKind};
use crate::game::planting::shapes::{
    Piece, ROCK_RISE, ROCK_TALL, Role, TREE_FOOT, ico_long, margin, pieces, rock_extras, tree_extras,
};
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::rng::Lcg;

/// A kind's `collide`: every part collides.
pub const COLLIDE_ALL: &str = "yes";
/// None collides.
pub const COLLIDE_NONE: &str = "no";
/// Only a tree's trunk collides.
pub const COLLIDE_TRUNK: &str = "trunk";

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

/// What a part is to the kind's finishes and collision.
#[derive(Clone, Copy, PartialEq, Eq)]
enum Part {
    /// Wood: a trunk.
    Trunk,
    /// Wood that never collides: a limb, a soil ring.
    Wood,
    /// The plant's own mass or green.
    Mass,
    /// A moss pad.
    Moss,
}

/// The parts of every placement whose kind is built, in the table's order, each tagged `tag`.
pub fn planting(t: &HallTable, tag: PieceTag, tol: f64) -> Result<Vec<PlantPart>> {
    let mut out = Vec::new();
    for (row, plant) in t.plants.iter().enumerate() {
        out.extend(placement(t, row, plant, tag, tol)?);
    }
    Ok(out)
}

/// One placement's parts; none for a kind that waits. A bed's top holds a rock's foot within `tol`.
pub fn placement(t: &HallTable, row: usize, plant: &Plant, tag: PieceTag, tol: f64) -> Result<Vec<PlantPart>> {
    let PlantStatus::Built(build) = plant_status(plant.kind) else {
        return Ok(Vec::new());
    };
    let kind = t.plant_kind(plant.kind)?;
    let entries = kind.finishes();
    let want = match build {
        PlantBuild::Lens | PlantBuild::Shrub => 1,
        PlantBuild::Rock | PlantBuild::Tree => 2,
    };
    if entries.len() != want {
        return Err(data(format!(
            "{}'s finishes {}: {want} wanted",
            plant.kind, kind.finish
        )));
    }
    let made: Vec<(Part, Local, DetailLayer)> = match build {
        PlantBuild::Lens => lens(plant, tag)?,
        PlantBuild::Shrub => shrub(plant),
        PlantBuild::Rock => rock(t, row, plant, tag, tol)?,
        PlantBuild::Tree => tree(row, plant, tag)?,
    };
    made.into_iter()
        .map(|(part, local, layer)| {
            let entry = match part {
                Part::Trunk | Part::Wood => entries[0],
                Part::Mass if build == PlantBuild::Tree => entries[1],
                Part::Mass => entries[0],
                Part::Moss => entries[1],
            };
            let collide = match kind.collide.as_str() {
                COLLIDE_ALL => true,
                COLLIDE_NONE => false,
                COLLIDE_TRUNK => part == Part::Trunk,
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

/// A constructor's piece as a part in J's frame.
fn local(p: &Piece) -> Local {
    Local {
        shape: p.shape,
        centre: p.centre,
        axes: p.axes,
        size: p.size,
    }
}

/// An azalea: `planting`'s lens of the mass from the foot to `h`.
fn lens(plant: &Plant, tag: PieceTag) -> Result<Vec<(Part, Local, DetailLayer)>> {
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
fn shrub(plant: &Plant) -> Vec<(Part, Local, DetailLayer)> {
    let [x, y, z] = plant.at;
    shrub_discs(Vec3::new(x, y, z), plant.r, plant.h)
        .into_iter()
        .map(|d| (Part::Mass, d, DetailLayer::Shrub))
        .collect()
}

/// A rock: `planting`'s two, `rock_extras`' two and its moss pad (module doc).
fn rock(t: &HallTable, row: usize, plant: &Plant, tag: PieceTag, tol: f64) -> Result<Vec<(Part, Local, DetailLayer)>> {
    // The base stands `ROCK_RISE / ROCK_TALL` of the semi-axis under the centre; the cap reaches `ico_long` of it.
    let foot = ROCK_RISE / ROCK_TALL;
    let semi_y = plant.h / (foot + ico_long());
    let m = mass(plant, Mat::Rock, foot * semi_y, semi_y, tag);
    let rock = Planting {
        kind: PlantKind::Rock,
        masses: vec![m],
        trunk: None,
    };
    let mut made: Vec<(Part, Local, DetailLayer)> = pieces(&rock)?
        .iter()
        .chain(&rock_extras(&m))
        .map(|p| (Part::Mass, local(p), DetailLayer::Planting))
        .collect();
    let [x, y, z] = plant.at;
    let others = t
        .plants
        .iter()
        .enumerate()
        .filter(|(k, p)| *k != row && p.kind == HallPlantKind::Rock)
        .map(|(_, p)| (p.at[0] - x).hypot(p.at[2] - z) - (1.0 + margin(PlantKind::Rock)) * p.r)
        .fold(f64::INFINITY, f64::min);
    let radius = (MOSS_ROCK * plant.r).min(bed_room(t, plant, tol)).min(others);
    if radius >= ico_long() * plant.r {
        made.push((Part::Moss, moss_pad(Vec3::new(x, y, z), radius), DetailLayer::Planting));
    }
    Ok(made)
}

/// How far the foot of `plant` stands inside the bed or lawn of its element whose top holds it within `tol`: 0 when
/// none does.
fn bed_room(t: &HallTable, plant: &Plant, tol: f64) -> f64 {
    let [x, y, z] = plant.at;
    t.pieces
        .iter()
        .filter(|p| p.key == plant.key && matches!(p.class, ClassId::Moss | ClassId::Lawn))
        .filter_map(|p| {
            let top = p.centre[1] + p.size[1] / 2.0;
            let (s, c) = p.yaw.to_radians().sin_cos();
            let (dx, dz) = (x - p.centre[0], z - p.centre[2]);
            let (u, w) = (dx * c + dz * s, -dx * s + dz * c);
            let room = (p.size[0] / 2.0 - u.abs()).min(p.size[2] / 2.0 - w.abs());
            ((top - y).abs() <= tol && room >= 0.0).then_some(room)
        })
        .fold(0.0, f64::max)
}

/// A zelkova: `planting::tree` and `tree_extras`, its soil ring and understorey shrub (module doc).
fn tree(row: usize, plant: &Plant, tag: PieceTag) -> Result<Vec<(Part, Local, DetailLayer)>> {
    let a = plant.r;
    let rise = TREE_FOOT * a;
    let m = mass(plant, Mat::Green, rise, plant.h - rise, tag);
    let tree = Planting {
        kind: PlantKind::Tree,
        masses: vec![m],
        trunk: None,
    };
    let mut made: Vec<(Part, Local, DetailLayer)> = pieces(&tree)?
        .iter()
        .chain(&tree_extras(&m)?)
        .map(|p| {
            let part = match p.role {
                Role::Trunk => Part::Trunk,
                Role::Limb | Role::Rib => Part::Wood,
                Role::Mass => Part::Mass,
            };
            (part, local(p), DetailLayer::Planting)
        })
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
