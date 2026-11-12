//! T10: the edge trim round the lintel's underside, in the lintel's finish: a stepped border hanging from the lintel
//! round the opening's ceiling (the glass under the lintel, whose outline is the opening's), [`COURSES`] one inside
//! the other, the outer the deeper. The border keeps [`SET`] inside the glass's outline all round, so it stays out of
//! the legs' inner-face recesses and off the planes of the glass's edges and the lintel's faces, and it drops past the
//! glass, so its soffit shows under it.

use geom::Vec3;

use super::FLAGS;
use super::names::{Item, LINTEL, LINTEL_GLASS};
use super::rows::{AXES, axes, boxes_of, finish_of, sizes, upright};
use super::solids::SEAT;
use crate::game::{DetailInputs, DetailPart};
use crate::lower::solid::cuboid;

/// How far the border's outer edge keeps inside the glass's outline, studs.
pub const SET: f64 = 0.5;
/// The border's courses, outer first: each one's width and how far it drops below the glass, studs.
pub const COURSES: [[f64; 2]; 2] = [[1.5, 1.2], [1.5, 0.5]];
/// The two sides of an axis.
const SIDES: [f64; 2] = [-1.0, 1.0];

/// The trim of the inputs' tower.
pub fn lintel(inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    let mut out = Vec::new();
    let Some(stone) = boxes_of(inputs, LINTEL).first().copied() else {
        return out;
    };
    let Some(finish) = finish_of(inputs, &stone.tag) else {
        return out;
    };
    for glass in boxes_of(inputs, LINTEL_GLASS) {
        let (ax, size) = (axes(glass), sizes(glass));
        let Some(up) = upright(&ax) else {
            continue;
        };
        let level: Vec<usize> = (0..AXES).filter(|k| *k != up).collect();
        let [p, q] = level[..] else {
            continue;
        };
        let (top, foot) = (glass.centre.z + size[up] / 2.0, glass.centre.z - size[up] / 2.0);
        let mut inset = SET;
        for [width, drop] in COURSES {
            let (z0, z1) = (foot - drop, top + SEAT);
            let at = |along: Vec3, off: f64| {
                let c = glass.centre + along * off;
                Vec3::new(c.x, c.y, (z0 + z1) / 2.0)
            };
            // The two sides along `p` run the border's whole length; the two along `q` fit between them.
            let long = size[p] - 2.0 * inset;
            let short = size[q] - 2.0 * (inset + width);
            for side in SIDES {
                let edge_q = side * (size[q] / 2.0 - inset - width / 2.0);
                let edge_p = side * (size[p] / 2.0 - inset - width / 2.0);
                for solid in [
                    cuboid(at(ax[q], edge_q), ax[p], ax[q], [long, width, z1 - z0]),
                    cuboid(at(ax[p], edge_p), ax[q], ax[p], [short, width, z1 - z0]),
                ] {
                    out.push(DetailPart {
                        at: [Item::Lintel.index(), 0, 0],
                        solid,
                        finish: finish.clone(),
                        tag: stone.tag,
                        flags: FLAGS,
                        name: None,
                    });
                }
            }
            inset += width;
        }
    }
    out
}
