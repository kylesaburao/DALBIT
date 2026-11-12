//! The wayfinding totem (`totem`, `seoul_landscape_entry.py:166`): a dark-stone stele on a base with a brass cap on the
//! entry plaza's south walk; on its west face (to arrivals) and its east face (to leavers), 한마당 / CONVERGENCE, then
//! the three towers' names in the order they stand from the reader's left to right, each in two rows (Korean over
//! English), as lettered plates down the face.

use geom::Vec2;
use geom::pymath::{degrees, py_mod};
use poly::Rect;
use seoul_core::facts::tower_key::TowerKey;

use crate::consts::base::{D_SIGN_GAP, D_SIGN_H, D_SIGN_T, D_TOTEM};
use crate::consts::entry::{HALF_TURN_DEG, TOTEM_LINES, TOTEM_SET_IN_GRIDS, TURN_DEG, TotemLine, WRAP_SHIFT_DEG};
use crate::error::SiteError;
use crate::fills::entry::paving::EntryFrame;
use crate::fills::plaza::slab::{Rules, Slab};
use crate::names::rows::family;
use crate::names::rows::finish as look;

/// A totem part and, for a lettered plate, its sign (face, text).
#[derive(Clone, Debug, PartialEq)]
pub struct TotemPart {
    /// The part.
    pub slab: Slab,
    /// The sign on it.
    pub sign: Option<(&'static str, &'static str)>,
}

/// A bearing's angle to a reader looking along `view` (degrees, in (-180, 180], positive to the left; `relative`).
#[must_use]
pub fn relative(bearing: f64, view: f64) -> f64 {
    py_mod(bearing - view + WRAP_SHIFT_DEG, TURN_DEG) - HALF_TURN_DEG
}

fn part(cx: f64, cy: f64, hu: f64, hv: f64, z: (f64, f64), finish: &'static str) -> Slab {
    Slab {
        rect: Rect::new(Vec2::new(cx, cy), hu, hv, 0.0),
        z0: z.0,
        z1: z.1,
        finish,
        family: family::ENTRY,
        flags: look::LOCKED,
        surface: None,
        base: false,
    }
}

/// `site.entry.totem`: the stele, its cap and its lettered plates, both faces; `landmarks` are the towers' points (their footprints'
/// centroids, `seoul_plan.tower_landmark`).
pub fn totem(f: &EntryFrame, rules: &Rules, landmarks: &[(TowerKey, Vec2)]) -> Result<Vec<TotemPart>, SiteError> {
    for t in TOTEM_LINES.iter().filter_map(|l| l.2) {
        if !landmarks.iter().any(|(k, _)| *k == t) {
            return Err(SiteError::Name(format!("the totem has no landmark for {}", t.key())));
        }
    }
    let [w, dpt, h, base, cap] = D_TOTEM;
    let cx = f.x0 + rules.paving.grid * TOTEM_SET_IN_GRIDS + dpt / 2.0 + base;
    let cy = f.y[0] + f.walk_w / 2.0;
    let plain = |slab| TotemPart { slab, sign: None };
    let mut out = vec![
        plain(part(
            cx,
            cy,
            dpt / 2.0 + base,
            w / 2.0 + base,
            (0.0, base),
            look::F_DARK,
        )),
        plain(part(cx, cy, dpt / 2.0, w / 2.0, (base, h - cap), look::F_DARK)),
        plain(part(cx, cy, dpt / 2.0, w / 2.0, (h - cap, h), look::F_BRASS)),
    ];
    let (sh, gap, t) = (D_SIGN_H, D_SIGN_GAP, D_SIGN_T);
    for (side, face, view) in [(-1.0, look::FACE_LEFT, 0.0), (1.0, look::FACE_RIGHT, HALF_TURN_DEG)] {
        let mut z = h - cap - gap;
        let left_first = |line: &TotemLine| {
            landmarks
                .iter()
                .find(|(k, _)| Some(*k) == line.2)
                .map_or(0.0, |(_, p)| -relative(degrees((p.y - cy).atan2(p.x - cx)), view))
        };
        let mut rest: Vec<TotemLine> = TOTEM_LINES[1..].to_vec();
        rest.sort_by(|a, b| left_first(a).total_cmp(&left_first(b)));
        for (kr, en, _) in std::iter::once(TOTEM_LINES[0]).chain(rest) {
            for text in [kr, en] {
                let slab = part(
                    cx + side * (dpt / 2.0 + t / 2.0),
                    cy,
                    t / 2.0,
                    w / 2.0 - gap,
                    (z - sh, z),
                    look::F_DARK,
                );
                out.push(TotemPart {
                    slab,
                    sign: Some((face, text)),
                });
                z -= sh + gap;
            }
        }
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_bearing_reads_left_positive_within_half_a_turn() {
        assert_eq!(relative(90.0, 0.0), 90.0);
        assert_eq!(relative(-90.0, 0.0), -90.0);
        assert_eq!(relative(10.0, 180.0), -170.0);
        assert_eq!(relative(180.0, 0.0), -180.0);
        assert_eq!(relative(350.0, 0.0), -10.0);
    }
}
