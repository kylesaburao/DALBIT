//! T9: cross ribs under each of SKY GATE's terrace soffits, in the soffit's finish: [`COUNT`] ribs along the terrace's
//! length, evenly spaced across its depth, hanging from the slab's underside across the brackets the study draws there
//! (which run the slab's shorter way, out from the leg). A rib is shallower than a bracket and its top is sunk in the
//! slab, so none of its faces lies in a bracket's plane, and it stops [`END_SET`] short of the slab's ends.

use super::FLAGS;
use super::names::{Item, SLAB};
use super::rows::{AXES, axes, boxes_of, sizes, upright};
use super::solids::SEAT;
use crate::game::layers::DetailLayer;
use crate::game::{DetailInputs, DetailPart};
use crate::lower::solid::cuboid;

/// The ribs under one terrace (the plan's T9: 5 each).
pub const COUNT: u32 = 5;
/// A rib's width, studs.
pub const WIDTH: f64 = 2.0;
/// How far it hangs below the slab, studs: less than the brackets it crosses.
pub const DEPTH: f64 = 2.0;
/// How far its ends stop short of the slab's, studs.
pub const END_SET: f64 = 2.0;

/// The ribs of the inputs' tower.
pub fn ribs(inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    let mut out = Vec::new();
    let mut terrace = 0;
    for slab in boxes_of(inputs, SLAB) {
        let (ax, size) = (axes(slab), sizes(slab));
        let Some(up) = upright(&ax) else {
            continue;
        };
        // Along the terrace: the slab's longer level axis.
        let level = (0..AXES).filter(|k| *k != up);
        let Some(run) = level.clone().max_by(|a, b| size[*a].total_cmp(&size[*b])) else {
            continue;
        };
        let Some(across) = level.clone().find(|k| *k != run) else {
            continue;
        };
        let under = slab.centre.z - size[up] / 2.0;
        for i in 0..COUNT {
            let off = size[across] * ((f64::from(i) + 0.5) / f64::from(COUNT) - 0.5);
            let mut centre = slab.centre + ax[across] * off;
            centre.z = under - (DEPTH - SEAT) / 2.0;
            out.push(DetailPart {
                at: [Item::Ribs.index(), terrace, 0],
                solid: cuboid(
                    centre,
                    ax[run],
                    ax[across],
                    [size[run] - 2.0 * END_SET, WIDTH, DEPTH + SEAT],
                ),
                finish: slab.finish.clone(),
                tag: slab.tag,
                layer: DetailLayer::Rib,
                flags: FLAGS,
                name: None,
            });
        }
        terrace += 1;
    }
    out
}
