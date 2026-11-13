//! A maple (and a low maple, the same drawing under the lower floor's level) from one placement, as the page draws it
//! (html line 414 at a5971150b: `trunks.push([x, b, z, 0.6, h * 0.55])` and two `crown` calls): an upright trunk
//! [`TRUNK_ACROSS`] across, [`TRUNK_TALL`] of the height, and the two drawn clumps ([`CLUMPS`]).
//!
//! - **The trunk** is one upright Cylinder, as drawn.
//! - **Each clump** is `planting`'s maple clump: its lens of three Blocks of the drawn crown (`super::crown`), and the
//!   twig from the trunk `planting` gives a clump off its trunk: the crown on the trunk takes none, the side crown one.

use geom::Vec3;

use super::{Made, Part, crown, local, part_of, upright_trunk};
use crate::Result;
use crate::game::hall::table::{Plant, data};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Mass, Plant as Planting, PlantKind};
use crate::game::planting::shapes::pieces;
use crate::names::Mat;
use crate::study::PieceTag;

/// The drawn trunk's diameter, studs (`cylY` is 0.5 in radius, so the drawn scale 0.6 is its diameter).
pub const TRUNK_ACROSS: f64 = 0.6;
/// The drawn trunk's height over the placement's (`h * 0.55`).
pub const TRUNK_TALL: f64 = 0.55;

/// A drawn clump (a `crown` call of line 414).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Clump {
    /// Its centre's offset from the foot across the ground over the placement's spread: x, then z.
    pub off: [f64; 2],
    /// Its centre's height over the placement's height.
    pub rise: f64,
    /// Its radius over the placement's spread.
    pub radius: f64,
    /// Its half height over the placement's height.
    pub half: f64,
}

/// The two drawn clumps as line 414 draws them: `crown(k, x, b + h * 0.74, z, r, h * 0.26)` and
/// `crown(k, x + r * 0.45, b + h * 0.6, z + r * 0.3, r * 0.6, h * 0.16)`.
pub const CLUMPS: [Clump; 2] = [
    Clump {
        off: [0.0, 0.0],
        rise: 0.74,
        radius: 1.0,
        half: 0.26,
    },
    Clump {
        off: [0.45, 0.3],
        rise: 0.6,
        radius: 0.6,
        half: 0.16,
    },
];

/// Why [`maple`] fails: a trunk of no height.
const NO_TRUNK: &str = "a maple's trunk has no height";

/// The maple of `plant` (module doc): its trunk, then each clump's parts.
pub fn maple(plant: &Plant, tag: PieceTag) -> Result<Vec<Made>> {
    let [x, y, z] = plant.at;
    let foot = Vec3::new(x, y, z);
    let tall = TRUNK_TALL * plant.h;
    let trunk = upright_trunk(foot, TRUNK_ACROSS, tall);
    let stem = Local::tube(foot, foot + Vec3::Y * tall, TRUNK_ACROSS).ok_or_else(|| data(NO_TRUNK.to_owned()))?;
    let clumps: Vec<Mass> = CLUMPS
        .iter()
        .map(|c| {
            let centre = foot + Vec3::new(c.off[0] * plant.r, c.rise * plant.h, c.off[1] * plant.r);
            crown(Mat::Maple, centre, c.radius * plant.r, c.half * plant.h, tag)
        })
        .collect();
    let made = pieces(&Planting {
        kind: PlantKind::Maple,
        masses: clumps,
        trunk: Some(trunk),
    })?;
    let mut out = vec![(Part::Trunk, stem, DetailLayer::Planting)];
    out.extend(made.iter().map(|p| (part_of(p.role), local(p), DetailLayer::Planting)));
    Ok(out)
}
