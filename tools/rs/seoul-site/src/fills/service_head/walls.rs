//! A service head's walls (`seoul_landscape.py:825`, `walls_round`): the walls between its box and its opening on its
//! walled sides (west and east the full depth, south and north between them), the one on the door's face round the
//! door's gap with its header and a threshold; each piece cut clear of the other owners by a joint. The walls and the
//! threshold stand on the plate's top and close the street from below under them.

use geom::Vec2;
use poly::Rect;
use poly::fit::clip_all;

use crate::consts::geom::MIN_PIECE;
use crate::error::SiteError;
use crate::facts::{Face, PlanRect, Surface};
use crate::fills::out::{Course, Out};
use crate::names::rows::family;
use crate::names::rows::finish::{F_DARK, F_SLAB};
use crate::primaries::frame::doors::{door_gap, face_side};

/// A head's door as its walls lay it: its face, its wall's outer coordinate, and the gap's ends along the face.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Door {
    /// The face.
    pub face: Face,
    /// The wall's outer coordinate (x on W or E, y on S or N).
    pub edge: f64,
    /// The gap's low end.
    pub g0: f64,
    /// Its high end.
    pub g1: f64,
}

/// What a head's walls read.
#[derive(Clone, Copy, Debug)]
pub struct Walls<'a> {
    /// The head's box.
    pub rect: PlanRect,
    /// The opening.
    pub opening: PlanRect,
    /// The walled sides (0 west, 1 south, 2 east, 3 north), in order.
    pub sides: &'a [u8],
    /// The walls' height.
    pub h: f64,
    /// The door's face.
    pub face: Face,
    /// The door's span along the face, when Below's is placed.
    pub span: Option<[f64; 2]>,
    /// The plate's top.
    pub road_z: f64,
    /// A door's head height (Plan's `DOOR_H`).
    pub door_h: f64,
    /// The house joint.
    pub joint: f64,
    /// The Meta row.
    pub meta: u32,
}

/// The walls into `o`, cut clear of `owners`: the door they leave.
pub fn walls_round(o: &mut Out, w: &Walls<'_>, owners: &[&[Vec2]]) -> Result<Door, SiteError> {
    let [x0, y0, x1, y1] = w.rect;
    let [ox0, oy0, ox1, oy1] = w.opening;
    let door_side = face_side(w.face);
    if !w.sides.contains(&door_side) {
        return Err(SiteError::Name(format!(
            "a head over {:?} has no {:?} wall for its door",
            w.opening, w.face
        )));
    }
    let mut out = None;
    for &side in w.sides {
        // the wall's rect across (a0, a1) and along (b0, b1) it, along x or not
        let (a0, a1, b0, b1, along_x) = match side {
            0 => (x0, ox0, y0, y1, false),
            2 => (ox1, x1, y0, y1, false),
            1 => (y0, oy0, ox0, ox1, true),
            _ => (oy1, y1, ox0, ox1, true),
        };
        let mut put = |c0: f64, c1: f64, course: Course<'_>| -> Result<(), SiteError> {
            let r = if along_x {
                Rect::new(
                    Vec2::new((c0 + c1) / 2.0, (a0 + a1) / 2.0),
                    (c1 - c0) / 2.0,
                    (a1 - a0) / 2.0,
                    0.0,
                )
            } else {
                Rect::new(
                    Vec2::new((a0 + a1) / 2.0, (c0 + c1) / 2.0),
                    (a1 - a0) / 2.0,
                    (c1 - c0) / 2.0,
                    0.0,
                )
            };
            if let Some(q) = clip_all(&r, owners, w.joint, MIN_PIECE) {
                o.part(&q, &course)?;
            }
            Ok(())
        };
        let wall = Course::new(w.road_z, w.h, F_DARK, family::SERVICE, w.meta).base();
        if side != door_side {
            put(b0, b1, wall)?;
            continue;
        }
        let [g0, g1] = door_gap(&w.opening, w.face, w.span);
        put(b0, g0, wall)?;
        put(g1, b1, wall)?;
        put(g0, g1, Course::new(w.door_h, w.h, F_DARK, family::SERVICE, w.meta))?;
        let sill = Course::new(w.road_z, 0.0, F_SLAB, family::SERVICE, w.meta)
            .surface(Surface::Pave)
            .base();
        put(g0, g1, sill)?;
        let edge = if matches!(w.face, Face::W | Face::S) { a0 } else { a1 };
        out = Some(Door {
            face: w.face,
            edge,
            g0,
            g1,
        });
    }
    out.ok_or_else(|| SiteError::Name("a head's door wall wasn't laid".to_owned()))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use crate::facts::FillFacts;
    use crate::names::ids::SECTION;
    use crate::names::kinds::SERVICE_HEAD;
    use seoul_core::ElementId;

    #[test]
    fn the_door_wall_leaves_a_centred_gap_with_header_and_sill() {
        let mut o = Out::new(ElementId::of(SECTION, SERVICE_HEAD, "ne_stair").unwrap());
        let w = Walls {
            rect: [-1.0, -1.0, 11.0, 21.0],
            opening: [0.0, 0.0, 10.0, 20.0],
            sides: &[0, 1, 3],
            h: 14.0,
            face: Face::W,
            span: None,
            road_z: -3.0,
            door_h: 8.0,
            joint: 0.1,
            meta: 0,
        };
        let door = walls_round(&mut o, &w, &[]).unwrap();
        assert_eq!(
            door,
            Door {
                face: Face::W,
                edge: -1.0,
                g0: 7.0,
                g1: 13.0
            }
        );
        let e = o
            .finish(
                FillFacts::default(),
                &crate::fills::out::swatches(),
                &crate::fills::out::district(),
            )
            .unwrap();
        // the west wall in two, its header and sill, then the south and north walls
        assert_eq!(e.rows.parts.len(), 6);
        assert_eq!(e.facts.tops.len(), 1);
        assert_eq!(e.facts.bases.len(), 5);
    }

    #[test]
    fn a_door_on_an_open_side_is_an_error() {
        let mut o = Out::new(ElementId::of(SECTION, SERVICE_HEAD, "ne_stair").unwrap());
        let w = Walls {
            rect: [0.0, 0.0, 10.0, 20.0],
            opening: [0.0, 0.0, 10.0, 20.0],
            sides: &[1, 3],
            h: 14.0,
            face: Face::E,
            span: None,
            road_z: -3.0,
            door_h: 8.0,
            joint: 0.1,
            meta: 0,
        };
        assert!(walls_round(&mut o, &w, &[]).is_err());
    }
}
