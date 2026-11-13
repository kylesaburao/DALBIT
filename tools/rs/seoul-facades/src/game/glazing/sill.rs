//! W6, GUST only: a sill at each tier's foot under each range of blades, inside the recess, in the tier eave's oak.
//!
//! GUST draws its leaning blades in two ranges on each main face, either side of the core (`study::gust::tier`). The
//! blades are read as built: those of one facade element (a block's face and tier) left and right of the face's
//! middle are a range each. A range's sill runs the reach of the blades' lean along the face (their long axes' ends,
//! which stay inside the range, clear of its piers and jambs), stands on the tier's foot
//! (the blades' own foot) [`SILL_H`] high, and is as deep as the recess less [`SILL_INSET`] at its front and back: the
//! recess's depth is twice the blades' distance out from the glass plane, where the study centres them.

use std::collections::BTreeMap;

use super::pieces::{Basis, HALF, StudyBox, UP, by_site, dot};
use super::sink::{Item, Sink};
use crate::game::elements::Slot;
use crate::lower::finish::finish;
use crate::lower::limits::EPS;
use crate::names::{Builder, Mat};
use crate::study::gust::sites::tier;

/// GUST's blades: `fbox(T, 'bronze', f, u, yc, -rec / 2, b.bw, hl, rec - 3, sgn * 35 * D2R, lean)`.
pub(super) const BLADES: (Builder, u32) = (Builder::Gust, tier::BLADES);
/// A sill's height, studs.
const SILL_H: f64 = 1.5;
/// A sill's front and back inside the recess's, studs.
const SILL_INSET: f64 = 0.75;

/// One blade on its face: its middle along the face, its half reach along it, and its foot.
#[derive(Clone, Copy, Debug)]
struct Blade {
    /// Its centre along the glass edge from the edge's first point.
    u: f64,
    /// Half its long axis's reach along the edge.
    reach: f64,
    /// Its foot: its long axis's low end.
    foot: f64,
    /// Its centre's distance from the glass plane, positive on the side `out` points.
    off: f64,
}

/// Every blade range's sill.
pub fn sills(sink: &mut Sink<'_>) {
    let inputs = sink.inputs;
    let oak = finish(Mat::Oak, inputs.place.tower);
    let mut faces: BTreeMap<Slot, Vec<StudyBox>> = BTreeMap::new();
    for blade in by_site(inputs.t, BLADES) {
        if let Some(slot) = blade.slot(inputs.map) {
            faces.entry(slot).or_default().push(blade);
        }
    }
    for (slot, blades) in &faces {
        let slice = inputs
            .map
            .slices()
            .all()
            .iter()
            .find(|s| s.block == slot.b && s.tier == slot.t);
        // A facade element's face is its slice outline's edge plus one; 0 is no face.
        let edge = usize::try_from(slot.f).ok().and_then(|f| f.checked_sub(1));
        let (Some(slice), Some(edge)) = (slice, edge) else {
            continue;
        };
        let n = slice.outline.len();
        let (a, b) = (slice.outline[edge % n], slice.outline[(edge + 1) % n]);
        let len = (b[0] - a[0]).hypot(b[1] - a[1]);
        if len <= EPS {
            continue;
        }
        let e = [(b[0] - a[0]) / len, 0.0, (b[1] - a[1]) / len];
        let normal = [-e[2], 0.0, e[0]];
        let on_face: Vec<Blade> = blades
            .iter()
            .map(|blade| {
                let d = [blade.centre[0] - a[0], 0.0, blade.centre[2] - a[1]];
                let long = (0..blade.size.len())
                    .max_by(|i, j| blade.size[*i].total_cmp(&blade.size[*j]))
                    .unwrap_or(1);
                Blade {
                    u: dot(d, e),
                    reach: dot(blade.axes[long], e).abs() * blade.size[long] / HALF,
                    foot: blade.centre[1] - dot(blade.axes[long], UP).abs() * blade.size[long] / HALF,
                    off: dot(d, normal),
                }
            })
            .collect();
        let place = inputs.place;
        let basis = Basis {
            origin: place.point([a[0], 0.0, a[1]]),
            along: place.vector(e),
            up: place.vector(UP),
            out: place.vector(normal),
        };
        let (near, far): (Vec<Blade>, Vec<Blade>) = on_face.iter().partition(|blade| blade.u < len / HALF);
        for range in [near, far] {
            let Some(first) = range.first() else {
                continue;
            };
            let from = range.iter().map(|b| b.u - b.reach).fold(f64::INFINITY, f64::min);
            let to = range.iter().map(|b| b.u + b.reach).fold(f64::NEG_INFINITY, f64::max);
            let foot = range.iter().map(|b| b.foot).fold(f64::INFINITY, f64::min);
            let deep = first.off.abs() * HALF - SILL_INSET * HALF;
            let solid = basis.boxed(
                [(from + to) / HALF, foot + SILL_H / HALF, first.off],
                [to - from, SILL_H, deep],
            );
            sink.add(Item::Sill, slot, solid, &oak, blades[0].tag);
        }
    }
}
