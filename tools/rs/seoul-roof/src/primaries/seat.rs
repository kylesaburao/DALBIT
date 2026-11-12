//! `roof.seat.<T>`'s rule (`seoul_roof._build_inputs`' loop, `seoul_roof.py:639`): a tower's seat. Its face is the
//! seat line at the spring's height between the joint's end rays (`face_at`); the spine's spring lies on the face on
//! the truss's bearing, set back toward the stage until its end plate clears every seat line through the plate's
//! height (`seat_on_face`, rule A1: an exact slide, [`plate_setback`], not the Python's bisection); its tower edge is
//! [`super::edge::tower_edge`]; its members the keep-offs' band members.

use geom::Vec2;
use geom::pymath::radians;
use seoul_core::consts::seat::STONE_SHOE_DEPTH;
use seoul_core::facts::shell::Seat;
use seoul_core::facts::stone::TowerStoneSpec;
use seoul_core::facts::{MemberSection, RoofTower};
use seoul_core::frames::yaw;
use seoul_towerkit::{edge_stone_at, pushed};

use crate::primaries::band::{SeatFrame, band_heights};
use crate::primaries::edge::tower_edge;
use crate::primaries::error::{PrimaryError, Result};
use crate::primaries::keepoff::KeepOffs;
use crate::primaries::plan::{near_chain, ray_point};
use crate::primaries::slot::SlotLines;

/// A kit tower's seat line at `z` (`outline_at`: `seat_at(edge_stone_at(spec, root), standoff(STONE_SHOE_DEPTH))`):
/// its stone without its fins pushed out by the seat's shoe depth on stone plus SET, each corner mitred.
pub fn seat_line(spec: &TowerStoneSpec, root: Vec2, z: f64) -> Result<Vec<Vec2>> {
    Ok(pushed(&edge_stone_at(spec, root, z)?, STONE_SHOE_DEPTH + spec.kit.set)?)
}

/// `_face_rays(ctx, tower)`: the joint's end rays, plan radians (right, left).
#[must_use]
pub fn face_rays(t: &RoofTower) -> (f64, f64) {
    let half = radians(t.half_deg);
    let a = radians(yaw(t.bearing));
    (a - half, a + half)
}

/// How far the spine's end plate (`w` wide, square to `u`, centred on `point`) must move along `u` (toward the
/// stage) before no outline has any part in front of it within its width: the farthest any outline reaches along
/// `u` inside the plate's strip, or 0.
#[must_use]
pub fn plate_setback(outlines: &[Vec<Vec2>], point: Vec2, u: Vec2, w: f64) -> f64 {
    let left = Vec2::new(-u.y, u.x);
    let half = w / 2.0;
    let mut reach = 0.0_f64;
    for (a, b) in outlines.iter().flat_map(|o| poly::polygon::sides(o)) {
        let (sa, ta) = ((a - point).dot(u), (a - point).dot(left));
        let (sb, tb) = ((b - point).dot(u), (b - point).dot(left));
        // The side's part inside |t| <= half, as a parameter range along it.
        let (mut lo, mut hi) = (0.0_f64, 1.0_f64);
        let dt = tb - ta;
        for bound in [-half, half] {
            if dt.abs() < f64::EPSILON {
                continue;
            }
            let at = (bound - ta) / dt;
            let entering = (bound < 0.0) == (dt > 0.0);
            if entering { lo = lo.max(at) } else { hi = hi.min(at) }
        }
        if dt.abs() < f64::EPSILON && ta.abs() > half {
            continue;
        }
        if lo > hi {
            continue;
        }
        reach = reach.max(sa + (sb - sa) * lo).max(sa + (sb - sa) * hi);
    }
    reach
}

/// The spine's spring (`spine_spring`): the face point on the truss's bearing set back by [`plate_setback`] over the
/// seat lines through the plate's height. An error when it would set back further than the plate's width (the
/// Python's raise).
pub fn spring(
    key: seoul_core::facts::tower_key::TowerKey,
    face: &[Vec2],
    root: Vec2,
    angle: f64,
    section: MemberSection,
    plate: &[Vec<Vec2>],
) -> Result<Vec2> {
    let point = ray_point(root, face, angle)?;
    let u = Vec2::new(-angle.cos(), -angle.sin());
    let d = plate_setback(plate, point, u, section.w);
    if d > section.w {
        return Err(PrimaryError::PlateInside(key));
    }
    Ok(Vec2::new(point.x + u.x * d, point.y + u.y * d))
}

/// The tower's seat, its seat lines read through `outline_at`.
pub fn seat(
    tower: &RoofTower,
    frame: &SeatFrame,
    root: Vec2,
    outline_at: &impl Fn(f64) -> Result<Vec<Vec2>>,
    lines: &SlotLines,
    offs: &KeepOffs,
) -> Result<Seat> {
    let (right, left) = face_rays(tower);
    let (z, s) = (frame.spring_z, frame.section);
    let face = near_chain(root, &outline_at(z)?, right, left)?;
    let plate = band_heights(z - s.h / 2.0, z + s.h / 2.0)
        .into_iter()
        .map(outline_at)
        .collect::<Result<Vec<_>>>()?;
    let spring = spring(tower.key, &face, root, frame.truss.angle, s, &plate)?;
    Ok(Seat {
        key: tower.key,
        truss: frame.truss,
        spine_section: s,
        spring,
        spring_z: z,
        deck_z: frame.deck_z,
        face,
        edge: tower_edge(root, right, left, lines, offs)?,
        members: offs.members.clone(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_plate_slides_off_an_oblique_face_exactly() {
        // A tower behind the plate (toward -x), its face x = y / 10 oblique to it: a plate 4 wide centred on the
        // origin, the stage toward +x, has the face 0.2 in front of it at its end y = 2.
        let face = vec![
            Vec2::new(-10.0, -100.0),
            Vec2::new(10.0, 100.0),
            Vec2::new(-50.0, 100.0),
            Vec2::new(-50.0, -100.0),
        ];
        let d = plate_setback(std::slice::from_ref(&face), Vec2::ZERO, Vec2::new(1.0, 0.0), 4.0);
        assert!((d - 0.2).abs() < 1e-12, "{d}");
        let after = plate_setback(&[face], Vec2::new(d, 0.0), Vec2::new(1.0, 0.0), 4.0);
        assert!(after.abs() < 1e-12);
    }
}
