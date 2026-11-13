//! A bamboo clump from one placement, as the page draws it (html lines 410 and 415 at a5971150b): [`CULMS`] culms,
//! each set off the foot by two seeded draws, an upright culm [`CULM_ACROSS`] across and [`CULM_TALL`] of the height,
//! with a crown on it.
//!
//! - **The draws** are the page's: one generator seeded [`SEED`] (`var seed = 7`, line 410; the study's [`Lcg`], the
//!   same multiplier, increment and span), drawn only by the bamboo, [`DRAWS`] a clump in the table's order, x before z
//!   each culm (`ox = (rnd() - 0.5) * 2.4, oz = ...`). A placement's draws follow every bamboo placement's before it
//!   ([`draws`]), so each clump stands as the page drew it.
//! - **A culm** is one upright Cylinder, as drawn (the drawing leans none).
//! - **A crown** is `planting`'s bamboo crown: its lens of three Blocks of the drawn crown (`super::crown`).
//! - **The node rings** are `garden_fit`'s ([`NODE_R`] of the culm across, [`NODE_H`] high), two a culm at
//!   [`NODE_SHARES`] of its length.

use geom::Vec3;

use super::{Made, Part, crown, local};
use crate::Result;
use crate::game::garden_fit::plants::{NODE_H, NODE_R};
use crate::game::hall::keys::PlantKind as HallPlantKind;
use crate::game::hall::table::{HallTable, Plant, data};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Plant as Planting, PlantKind};
use crate::game::planting::shapes::pieces;
use crate::game::planting::stems::Culm;
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::rng::Lcg;

/// The page's generator's seed (`var seed = 7`, line 410).
pub const SEED: u32 = 7;
/// The culms a clump (line 415's `for (var i = 0; i < 3; i++)`).
pub const CULMS: usize = 3;
/// The draws a clump: two a culm, x then z.
pub const DRAWS: usize = 2 * CULMS;
/// A draw's middle and its span, studs (`(rnd() - 0.5) * 2.4`): a culm stands up to half the span off the foot each
/// way.
pub const DRAW_MID: f64 = 0.5;
pub const DRAW_SPAN: f64 = 2.4;
/// The drawn culm's diameter, studs (`cylY` is 0.5 in radius, so the drawn scale 0.35 is its diameter), and its height
/// over the placement's (`h * 0.9`).
pub const CULM_ACROSS: f64 = 0.35;
pub const CULM_TALL: f64 = 0.9;
/// The drawn crown (`crown(k, x + ox, b + h * 0.82, z + oz, 1.5, h * 0.18)`): its centre's height over the
/// placement's, its radius in studs and its half height over the placement's height.
pub const CROWN_RISE: f64 = 0.82;
pub const CROWN_RADIUS: f64 = 1.5;
pub const CROWN_HALF: f64 = 0.18;
/// Where a culm's two node rings stand, as shares of its length: a third and two thirds up, so the culm reads in
/// three joints under its crown (the builder's call: `garden_fit`'s pitch leaves a short culm one ring, and the row
/// counts two).
pub const NODE_SHARES: [f64; 2] = [1.0 / 3.0, 2.0 / 3.0];

/// Why [`clump`] fails: a culm or ring of no length.
const NO_LENGTH: &str = "a bamboo culm or node ring has no length";

/// The page's generator as it stands at placement `row` of `t`: [`SEED`] after [`DRAWS`] for every bamboo placement
/// before it.
#[must_use]
pub fn draws(t: &HallTable, row: usize) -> Lcg {
    let before = t
        .plants
        .iter()
        .take(row)
        .filter(|p| p.kind == HallPlantKind::Bamboo)
        .count();
    let mut rng = Lcg(SEED);
    for _ in 0..before * DRAWS {
        rng.rnd();
    }
    rng
}

/// The clump of `plant` (module doc), drawing its culms' offsets from `rng`: each culm, then its crown's parts, then
/// its node rings.
pub fn clump(plant: &Plant, rng: &mut Lcg, tag: PieceTag) -> Result<Vec<Made>> {
    let [x, y, z] = plant.at;
    let mut out = Vec::new();
    for _ in 0..CULMS {
        let ox = (rng.rnd() - DRAW_MID) * DRAW_SPAN;
        let oz = (rng.rnd() - DRAW_MID) * DRAW_SPAN;
        let foot = Vec3::new(x + ox, y, z + oz);
        let culm = Culm {
            tag,
            foot,
            top: foot + Vec3::Y * (CULM_TALL * plant.h),
            width: CULM_ACROSS,
        };
        let stem = Local::tube(culm.foot, culm.top, culm.width).ok_or_else(|| data(NO_LENGTH.to_owned()))?;
        out.push((Part::Trunk, stem, DetailLayer::Planting));
        let head = crown(
            Mat::Bamboo,
            foot + Vec3::Y * (CROWN_RISE * plant.h),
            CROWN_RADIUS,
            CROWN_HALF * plant.h,
            tag,
        );
        let made = pieces(&Planting {
            kind: PlantKind::Bamboo,
            masses: vec![head],
            trunk: None,
        })?;
        out.extend(made.iter().map(|p| (Part::Mass, local(p), DetailLayer::Planting)));
        for share in NODE_SHARES {
            let along = share * culm.length();
            let ring = Local::tube(
                culm.point(along - NODE_H / 2.0),
                culm.point(along + NODE_H / 2.0),
                culm.width * NODE_R,
            )
            .ok_or_else(|| data(NO_LENGTH.to_owned()))?;
            out.push((Part::Mass, ring, DetailLayer::Planting));
        }
    }
    Ok(out)
}
