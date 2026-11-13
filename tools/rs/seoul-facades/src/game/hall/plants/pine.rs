//! A pine from one placement, as the page draws it (html line 412 at a5971150b: `trunks.push([x, b, z, 0.9, h * 0.8])`
//! and four `crown` calls): an upright trunk [`TRUNK_ACROSS`] across, [`TRUNK_TALL`] of the height, and the four drawn
//! pads ([`PADS`]).
//!
//! - **The trunk** is `planting::stems`' three lengths, cut at its [`TRUNK_CUTS`] on its upright centre line, each the
//!   drawn width (the drawing doesn't taper it).
//! - **Each pad** is `planting`'s pine pad: its lens of three Cylinders of the drawn crown (`super::crown`), and the
//!   branch from the trunk `planting` gives a pad off its trunk.
//! - **The top pad** stands on the trunk's axis clear above its head, which `planting` gives no branch; it takes a
//!   leader from the head up into it ([`leader`]), a bar as `planting`'s branches, so no pad floats.

use geom::Vec3;

use super::{Made, Part, crown, local, part_of, upright_trunk};
use crate::Result;
use crate::game::hall::table::{Plant, data};
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::planting::plants::{Mass, Plant as Planting, PlantKind, Trunk};
use crate::game::planting::shapes::{Piece, Role, TWIG_SHARE, ico_long, pieces};
use crate::game::planting::stems::TRUNK_CUTS;
use crate::names::Mat;
use crate::study::PieceTag;

/// The drawn trunk's diameter, studs (`cylY` is 0.5 in radius, so the drawn scale 0.9 is its diameter).
pub const TRUNK_ACROSS: f64 = 0.9;
/// The drawn trunk's height over the placement's (`h * 0.8`).
pub const TRUNK_TALL: f64 = 0.8;

/// A drawn pad (a `crown` call of line 412).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pad {
    /// Its centre's offset from the foot across the ground, studs: x, then z.
    pub off: [f64; 2],
    /// Its centre's height over the placement's height.
    pub rise: f64,
    /// Its radius over the placement's spread.
    pub radius: f64,
    /// Its half height over the placement's height.
    pub half: f64,
}

/// The four drawn pads, foot to top, as line 412 draws them: `crown(k, x + 1.2, b + h * 0.55, z, r * 0.8, h * 0.08)`,
/// `(x - 1.4, b + h * 0.7, z + 1, r * 0.9, h * 0.09)`, `(x + 0.5, b + h * 0.84, z - 1.2, r, h * 0.1)` and
/// `(x, b + h * 0.95, z, r * 0.6, h * 0.05)`.
pub const PADS: [Pad; 4] = [
    Pad {
        off: [1.2, 0.0],
        rise: 0.55,
        radius: 0.8,
        half: 0.08,
    },
    Pad {
        off: [-1.4, 1.0],
        rise: 0.7,
        radius: 0.9,
        half: 0.09,
    },
    Pad {
        off: [0.5, -1.2],
        rise: 0.84,
        radius: 1.0,
        half: 0.1,
    },
    Pad {
        off: [0.0, 0.0],
        rise: 0.95,
        radius: 0.6,
        half: 0.05,
    },
];

/// Why [`pine`] fails: a drawn length or leader of no length.
const NO_LENGTH: &str = "a pine's trunk length or leader has no length";

/// The pine of `plant` (module doc): its three trunk lengths, then each pad's parts, then any leader.
pub fn pine(plant: &Plant, tag: PieceTag) -> Result<Vec<Made>> {
    let [x, y, z] = plant.at;
    let foot = Vec3::new(x, y, z);
    let trunk = upright_trunk(foot, TRUNK_ACROSS, TRUNK_TALL * plant.h);
    let mut out = Vec::new();
    for pair in trunk.line.windows(2) {
        let length = match *pair {
            [a, b] => Local::tube(a, b, TRUNK_ACROSS),
            _ => None,
        };
        out.push((
            Part::Trunk,
            length.ok_or_else(|| data(NO_LENGTH.to_owned()))?,
            DetailLayer::Planting,
        ));
    }
    debug_assert_eq!(out.len(), TRUNK_CUTS.len());
    let pads: Vec<Mass> = PADS
        .iter()
        .map(|p| {
            let centre = foot + Vec3::new(p.off[0], p.rise * plant.h, p.off[1]);
            crown(Mat::Pine, centre, p.radius * plant.r, p.half * plant.h, tag)
        })
        .collect();
    let made = pieces(&Planting {
        kind: PlantKind::Pine,
        masses: pads.clone(),
        trunk: Some(trunk),
    })?;
    out.extend(made.iter().map(|p| (part_of(p.role), local(p), DetailLayer::Planting)));
    for pad in &pads {
        if let Some(bar) = leader(&trunk, pad, &made)? {
            out.push((Part::Wood, bar, DetailLayer::Planting));
        }
    }
    Ok(out)
}

/// A leader from the trunk's head to `pad`'s centre when no branch of `made` joins the pad and its lens's underside
/// (`LONG` of its half height under its centre, `planting::shapes`) stands above the head: a square bar
/// [`TWIG_SHARE`] of the trunk across, as `planting`'s branches.
fn leader(trunk: &Trunk, pad: &Mass, made: &[Piece]) -> Result<Option<Local>> {
    let head = trunk.line[trunk.line.len() - 1];
    let joined = made.iter().any(|p| p.role == Role::Limb && p.mass.centre == pad.centre);
    let under = pad.centre.y - ico_long() * pad.semi.y;
    if joined || under <= head.y {
        return Ok(None);
    }
    let width = 2.0 * trunk.half * TWIG_SHARE;
    Local::bar(head, pad.centre, [width, width])
        .map(Some)
        .ok_or_else(|| data(NO_LENGTH.to_owned()))
}
