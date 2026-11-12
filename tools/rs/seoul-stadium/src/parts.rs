//! The parts kernels (package ST1; `seoul_stadium_parts`): `slab`, `ring` and `prism` rows of a given width, read by
//! the drum, floor, joint and door nodes. Filled so far: [`prism`], a convex plan quad with a parallel pair extruded as
//! `seoul_stadium_geom.trapezoid_pieces`' boxes and wedges in the frame of its parallel sides, the oblique branch
//! included (the doored openings' thin panes take it: `_run`'s quads are parallelograms whose first parallel pair is
//! the short one).
//!
//! Plan studs, plan degrees, z in studs above the street. A piece is a [`Placed`] part (shape, centre, size, angles),
//! which the caller writes with its own finish, meta, flags and model.

use geom::pymath::{degrees, dist, radians};
use geom::{Vec2, Vec3};
use poly::Trapezoid;
use poly::pieces::{Piece, trapezoid_pieces};
use seoul_core::SeoulError;
use seoul_core::rows::Shape;

/// `WEDGE_PITCH_DEG` (`studio/context/seoul_stadium_parts.py:32`): stands a wedge's local +X up, so its triangle
/// lies in the plan.
pub const WEDGE_PITCH_DEG: f64 = 90.0;
/// `PARALLEL_EPS` (`seoul_stadium_parts.py:33`): sides whose unit directions' cross product is under this are
/// parallel.
pub const PARALLEL_EPS: f64 = 1e-9;
/// `QUAD_SIDES` (`seoul_stadium_parts.py:34`): a quadrilateral's corners.
const QUAD_SIDES: usize = 4;
/// What a prism error names.
const PRISM: &str = "seoul_stadium_parts.prism";

/// One placed part: shape, centre, size (sx, sy, sz in its own axes) and yaw, pitch, roll in degrees.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Placed {
    /// Box or wedge.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The size.
    pub size: Vec3,
    /// Yaw, pitch, roll.
    pub angles: [f64; 3],
}

/// `_unit`.
fn unit(v: Vec2) -> Vec2 {
    let length = v.x.hypot(v.y);
    Vec2::new(v.x / length, v.y / length)
}

/// `_to_plan`: a point of the frame at `origin`, turned `yaw_deg`, in plan.
fn to_plan(origin: Vec2, yaw_deg: f64, p: Vec2) -> Vec2 {
    let a = radians(yaw_deg);
    let (c, s) = (a.cos(), a.sin());
    Vec2::new(origin.x + p.x * c - p.y * s, origin.y + p.x * s + p.y * c)
}

/// `_wedge`: the wedge whose plan triangle has its right angle at `corner` and legs to `a_end` and `b_end`.
fn wedge(corner: Vec2, a_end: Vec2, b_end: Vec2, z0: f64, z1: f64) -> Placed {
    let (mut u_leg, mut v_leg) = (a_end, b_end);
    let (mut u, mut v) = (unit(corner - u_leg), unit(v_leg - corner));
    if u.x * v.y - u.y * v.x < 0.0 {
        (u_leg, v_leg) = (b_end, a_end);
        (u, v) = (unit(corner - u_leg), unit(v_leg - corner));
    }
    let (sz, sy) = (dist(corner, u_leg), dist(corner, v_leg));
    let cx = corner.x - sz / 2.0 * u.x + sy / 2.0 * v.x;
    let cy = corner.y - sz / 2.0 * u.y + sy / 2.0 * v.y;
    Placed {
        shape: Shape::Wedge,
        centre: Vec3::new(cx, cy, (z0 + z1) / 2.0),
        size: Vec3::new(z1 - z0, sy, sz),
        angles: [degrees(u.y.atan2(u.x)), WEDGE_PITCH_DEG, 0.0],
    }
}

/// `_framed_rows`: pieces given in a frame (local +x along `yaw_deg`) as parts.
fn framed(pieces: &[Piece], origin: Vec2, yaw_deg: f64, z0: f64, z1: f64) -> Vec<Placed> {
    pieces
        .iter()
        .map(|piece| match *piece {
            Piece::Box { x0, y0, x1, y1 } => {
                let c = to_plan(origin, yaw_deg, Vec2::new((x0 + x1) / 2.0, (y0 + y1) / 2.0));
                Placed {
                    shape: Shape::Box,
                    centre: c.at_z((z0 + z1) / 2.0),
                    size: Vec3::new(x1 - x0, y1 - y0, z1 - z0),
                    angles: [yaw_deg, 0.0, 0.0],
                }
            }
            Piece::Tri { corner, end_a, end_b } => wedge(
                to_plan(origin, yaw_deg, corner),
                to_plan(origin, yaw_deg, end_a),
                to_plan(origin, yaw_deg, end_b),
                z0,
                z1,
            ),
        })
        .collect()
}

/// `_parallel`: side a->b is parallel to side c->d.
fn parallel(a: Vec2, b: Vec2, c: Vec2, d: Vec2) -> bool {
    let (u, v) = (unit(b - a), unit(d - c));
    (u.x * v.y - u.y * v.x).abs() < PARALLEL_EPS
}

/// `_quad_trapezoid`: the quad in the frame of its side `q[start] -> q[start + 1]`: (origin, yaw, trapezoid).
fn quad_trapezoid(q: &[Vec2], start: usize) -> (Vec2, f64, Trapezoid) {
    let [p0, p1, p2, p3] = [0, 1, 2, 3].map(|k| q[(start + k) % QUAD_SIDES]);
    let u = unit(p1 - p0);
    let yaw = degrees(u.y.atan2(u.x));
    let local = |p: Vec2| {
        let d = p - p0;
        Vec2::new(d.x * u.x + d.y * u.y, -d.x * u.y + d.y * u.x)
    };
    let (l1, l2, l3) = (local(p1), local(p2), local(p3));
    let trap = Trapezoid {
        y0: 0.0,
        y1: (l2.y + l3.y) / 2.0,
        xl0: 0.0,
        xr0: l1.x,
        xl1: l3.x,
        xr1: l2.x,
    };
    (p0, yaw, trap)
}

/// `_signed_area` (`seoul_stadium_geom.py`), the shoelace sum halved.
fn signed_area(q: &[Vec2]) -> f64 {
    (0..q.len())
        .map(|i| {
            let (p, n) = (q[i], q[(i + 1) % q.len()]);
            p.x * n.y - n.x * p.y
        })
        .sum::<f64>()
        / 2.0
}

/// `prism(w, quad, z0, z1)`: a convex plan quad with at least one pair of parallel sides, extruded `z0..z1`, as the
/// pieces of its trapezoid in the frame of its first parallel pair (`_ccw` first). An error when the quad isn't 4
/// points or has no parallel pair.
pub fn prism(quad: &[Vec2], z0: f64, z1: f64) -> Result<Vec<Placed>, SeoulError> {
    if quad.len() != QUAD_SIDES {
        return Err(SeoulError::Row {
            place: PRISM.to_owned(),
            reason: format!("a prism takes 4 points, got {}", quad.len()),
        });
    }
    let q: Vec<Vec2> = if signed_area(quad) >= 0.0 {
        quad.to_vec()
    } else {
        quad.iter().rev().copied().collect()
    };
    let start = [0_usize, 1]
        .into_iter()
        .find(|&s| parallel(q[s], q[s + 1], q[if s == 0 { s + 3 } else { 0 }], q[s + 2]))
        .ok_or_else(|| SeoulError::Row {
            place: PRISM.to_owned(),
            reason: format!("the quad {q:?} has no parallel sides"),
        })?;
    let (origin, yaw, trap) = quad_trapezoid(&q, start);
    Ok(framed(&trapezoid_pieces(&trap), origin, yaw, z0, z1))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;

    #[test]
    fn a_rectangle_is_one_box_and_no_parallel_pair_is_an_error() {
        let square = [
            Vec2::new(0.0, 0.0),
            Vec2::new(2.0, 0.0),
            Vec2::new(2.0, 1.0),
            Vec2::new(0.0, 1.0),
        ];
        let parts = prism(&square, 0.0, 3.0).unwrap();
        assert_eq!(parts.len(), 1);
        assert_eq!(parts[0].shape, Shape::Box);
        assert_eq!(parts[0].centre, Vec3::new(1.0, 0.5, 1.5));
        let kite = [
            Vec2::new(0.0, 0.0),
            Vec2::new(2.0, 0.5),
            Vec2::new(3.0, 3.0),
            Vec2::new(0.5, 2.0),
        ];
        assert!(prism(&kite, 0.0, 1.0).is_err());
        assert!(prism(&square[..3], 0.0, 1.0).is_err());
    }
}
