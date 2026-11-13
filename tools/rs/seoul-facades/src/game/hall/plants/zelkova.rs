//! A zelkova from one placement, as the page draws it (html line 413 at a5971150b: `trunks.push([x, b, z, 1.2,
//! h * 0.55])` and three `crown` calls): an upright trunk [`TRUNK_ACROSS`] across standing on the foot, under the drawn
//! main crown ([`CROWN`]).
//!
//! - **The canopy** is `planting::tree` and `tree_extras` on the main crown read as a study blob (`super::crown`):
//!   their limbs from one fork, four lobes on the ground diagonals, two spurs and a crown Ball, without `tree`'s own
//!   short trunk.
//! - **The trunk** is one upright Cylinder from the foot, as drawn: [`TRUNK_TALL`] of the height, or up to the limbs'
//!   fork where that stands higher, a designed join so every limb starts on the trunk's head. On the hall's
//!   zelkovas (`r` 7, `h` 25.7 to 28.5) the fork stands higher, so the trunk runs up to it.
//! - **The two drawn side crowns** are not built: the row counts 16 parts, and the spurs and the diagonal lobes stand
//!   for them.
//! - **The foot** keeps `garden_fit`'s soil ring and one understorey shrub of the canopy's green, turned round the
//!   trunk by a turn drawn from the placement's row ([`SHRUB_SEED`] plus the row), so the build is the same each run.

use std::f64::consts::TAU;

use geom::Vec3;

use super::{Made, Part, crown, local, part_of};
use crate::Result;
use crate::game::garden_fit::plants::{SHRUB_SEED, soil_ring, understorey_discs};
use crate::game::hall::table::{Plant, data};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Plant as Planting, PlantKind};
use crate::game::planting::shapes::{Role, pieces, tree_extras};
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::rng::Lcg;

/// The drawn trunk's diameter, studs (`cylY` is 0.5 in radius, so the drawn scale 1.2 is its diameter).
pub const TRUNK_ACROSS: f64 = 1.2;
/// The drawn trunk's height over the placement's (`h * 0.55`).
pub const TRUNK_TALL: f64 = 0.55;

/// The drawn main crown: its centre's height and its half height over the placement's height, and its radius over the
/// placement's spread (`crown(k, x, b + h * 0.72, z, r, h * 0.28)`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Crown {
    /// Its centre's height over the placement's height.
    pub rise: f64,
    /// Its radius over the placement's spread.
    pub radius: f64,
    /// Its half height over the placement's height.
    pub half: f64,
}

/// The main crown as line 413 draws it.
pub const CROWN: Crown = Crown {
    rise: 0.72,
    radius: 1.0,
    half: 0.28,
};

/// Why [`zelkova`] fails: `planting::tree` made no limb to fork from.
const NO_FORK: &str = "a zelkova's canopy has no limb";
/// Why [`zelkova`] fails: a trunk of no height.
const NO_TRUNK: &str = "a zelkova's trunk has no height";

/// The zelkova of `plant`, the table's row `row` (module doc): its trunk, its canopy, its soil ring and its understorey
/// shrub.
pub fn zelkova(row: usize, plant: &Plant, tag: PieceTag) -> Result<Vec<Made>> {
    let [x, y, z] = plant.at;
    let foot = Vec3::new(x, y, z);
    let mass = crown(
        Mat::Green,
        foot + Vec3::Y * (CROWN.rise * plant.h),
        CROWN.radius * plant.r,
        CROWN.half * plant.h,
        tag,
    );
    let tree = Planting {
        kind: PlantKind::Tree,
        masses: vec![mass],
        trunk: None,
    };
    let canopy: Vec<_> = pieces(&tree)?
        .into_iter()
        .chain(tree_extras(&mass)?)
        .filter(|p| p.role != Role::Trunk)
        .collect();
    // A limb runs from the fork along its `u`, so the fork is its lowest end.
    let fork = canopy
        .iter()
        .filter(|p| p.role == Role::Limb)
        .map(|p| (p.centre - p.axes[0] * (p.size[0] / 2.0)).y)
        .reduce(f64::min)
        .ok_or_else(|| data(NO_FORK.to_owned()))?;
    let top = (y + TRUNK_TALL * plant.h).max(fork);
    let stem = Local::tube(foot, Vec3::new(x, top, z), TRUNK_ACROSS).ok_or_else(|| data(NO_TRUNK.to_owned()))?;
    let mut made = vec![(Part::Trunk, stem, DetailLayer::Planting)];
    made.extend(
        canopy
            .iter()
            .map(|p| (part_of(p.role), local(p), DetailLayer::Planting)),
    );
    made.push((Part::Wood, soil_ring(foot, plant.r), DetailLayer::Planting));
    let seed = SHRUB_SEED.wrapping_add(u32::try_from(row).unwrap_or(u32::MAX));
    let turn = Lcg(seed).rnd() * TAU;
    made.extend(
        understorey_discs(plant.r, foot, turn)
            .into_iter()
            .map(|d| (Part::Mass, d, DetailLayer::Shrub)),
    );
    Ok(made)
}
