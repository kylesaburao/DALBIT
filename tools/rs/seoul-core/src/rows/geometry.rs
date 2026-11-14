//! `seoul_rows`' plan-space helpers on geom: [`corners`] and [`bounds`] by rows.md's exact transform
//! ([`geom::Frame::from_row`]), [`solid_of`], a row's solid by those corners, and [`member_frame`], the yaw, pitch and
//! length `RowWriter.member` writes.
//!
//! Corner order is `seoul_rows.corners`': Roblox's local axes X (along sx), Y (along sz, up) and Z (along sy, plan -y
//! before yaw); a box's corner `4 * ix + 2 * iy + iz` has X, Y, Z signs from the bits, so corner 0 to corner
//! [`AXIS_CORNER`]`[a]` runs along local axis a. geom's plan-local axes are (u, v, w) = (X, -Z, Y).

use geom::pymath::{degrees, hypot};
use geom::solid::{Block, Wedge};
use geom::{Aabb3, Frame, RowAngles, Solid, Vec3};

use crate::error::{Result, SeoulError};
use crate::rows::part::{PITCH, Part, ROLL, YAW};
use crate::rows::value::Shape;

/// A box's corner index steps along Roblox local X, Y and Z (`seoul_rows_compact.AXIS_CORNER`).
pub const AXIS_CORNER: [usize; 3] = [4, 2, 1];
/// The size column along each Roblox local axis (`seoul_rows_compact.AXIS_SIZE`): X is sx, Y is sz, Z is sy, as
/// positions in [`Part::size`].
pub const AXIS_SIZE: [usize; 3] = [0, 2, 1];
/// The signs of a corner's half sizes.
const SIGNS: [f64; 2] = [-1.0, 1.0];

/// A Roblox-local point (X, Y, Z) as geom's plan-local (u, v, w).
fn local(x: f64, y: f64, z: f64) -> Vec3 {
    Vec3::new(x, -z, y)
}

/// The part's frame as the builder makes it.
#[must_use]
pub fn frame(part: &Part) -> Frame {
    let c = part.centre_f64();
    let a = part.angles_f64();
    Frame::from_row(
        Vec3::new(c[0], c[1], c[2]),
        RowAngles {
            yaw: a[YAW],
            pitch: a[PITCH],
            roll: a[ROLL],
        },
    )
}

/// The 8 corners of a box of half sizes (hx, hy, hz) on Roblox local X, Y, Z, in `seoul_rows`' order.
fn local_box(hx: f64, hy: f64, hz: f64) -> Vec<Vec3> {
    let mut out = Vec::with_capacity(SIGNS.len().pow(3));
    for sx in SIGNS {
        for sy in SIGNS {
            for sz in SIGNS {
                out.push(local(sx * hx, sy * hy, sz * hz));
            }
        }
    }
    out
}

/// The plan-space corners of a part (`seoul_rows.corners`): 8 for a box, 6 for a wedge (its four full-height-face
/// corners at local +Z, then the two bottom-edge corners at local -Z), and for a cyl or ball the 8 corners of the
/// oriented box that bounds it (a cyl sx long and min(sy, sz) across, a ball sx across).
#[must_use]
pub fn corners(part: &Part) -> Vec<Vec3> {
    let s = part.size_f64();
    let (hx, hy, hz) = (s[0] / 2.0, s[2] / 2.0, s[1] / 2.0);
    let pts = match part.shape {
        Shape::Box => local_box(hx, hy, hz),
        Shape::Wedge => {
            let mut out = Vec::new();
            for sx in SIGNS {
                for sy in SIGNS {
                    out.push(local(sx * hx, sy * hy, hz));
                }
            }
            for sx in SIGNS {
                out.push(local(sx * hx, -hy, -hz));
            }
            out
        }
        Shape::Cyl | Shape::Ring => {
            let r = hy.min(hz);
            local_box(hx, r, r)
        }
        Shape::Ball => local_box(hx, hx, hx),
    };
    let f = frame(part);
    pts.into_iter().map(|p| f.point_to_world(p)).collect()
}

/// A row's solid (`seoul_roof_checks_solids.solid_of`): a wedge row a [`Wedge`], any other row the oriented box of
/// its [`corners`] (a cyl's or a ring's box sx long and its least cross size across, a ball's sx cube: a ring reads as
/// its outer cylinder, never as nothing).
pub fn solid_of(part: &Part) -> Result<Solid> {
    let s = part.size_f64();
    let f = frame(part);
    Ok(match part.shape {
        Shape::Wedge => Solid::Wedge(Wedge::new(f, Vec3::new(s[0], s[1], s[2]))?),
        Shape::Box => Solid::Block(Block::new(f, Vec3::new(s[0], s[1], s[2]))?),
        Shape::Cyl | Shape::Ring => {
            let across = s[1].min(s[2]);
            Solid::Block(Block::new(f, Vec3::new(s[0], across, across))?)
        }
        Shape::Ball => Solid::Block(Block::new(f, Vec3::new(s[0], s[0], s[0]))?),
    })
}

/// The plan box over parts (`seoul_rows.bounds`, a cyl or ball by its bounding box); an error for no parts.
pub fn bounds(parts: &[Part]) -> Result<Aabb3> {
    let pts: Vec<Vec3> = parts.iter().flat_map(corners).collect();
    if pts.is_empty() {
        return Err(SeoulError::Row {
            place: "bounds".to_owned(),
            reason: "no parts".to_owned(),
        });
    }
    Ok(Aabb3::from_points(&pts)?)
}

/// A member from plan point `a` to `b` as `RowWriter.member` writes it: its centre (the midpoint), its length
/// `|b - a|` (sx) and its yaw and pitch in degrees (yaw the plan angle of b - a, 0 when plumb; pitch its rise); an
/// error when a and b are the same point. Lengths and angles are CPython's `math.hypot` and `math.degrees`
/// (`geom::pymath`), so they have the Python's bits.
pub fn member_frame(a: Vec3, b: Vec3) -> Result<(Vec3, f64, f64, f64)> {
    let d = b - a;
    let run = hypot(d.x, d.y);
    let length = hypot(run, d.z);
    if !(length > 0.0 && length.is_finite()) {
        return Err(SeoulError::Row {
            place: "member".to_owned(),
            reason: format!("a and b are the same point ({}, {}, {})", a.x, a.y, a.z),
        });
    }
    let yaw = if run > 0.0 { degrees(d.y.atan2(d.x)) } else { 0.0 };
    let pitch = degrees(d.z.atan2(run));
    let mid = Vec3::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0);
    Ok((mid, length, yaw, pitch))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::rows::value::{Finish, Flags, Ref};
    use geom::Milli;

    /// The corners' agreement.
    const CORNER_TOL: f64 = 1e-9;

    fn part(shape: Shape, size: [f64; 3], angles: [f64; 3]) -> Part {
        let m = |v: f64| Milli::from_f64(v).unwrap();
        Part {
            shape,
            centre: [m(10.0), m(20.0), m(5.0)],
            size: size.map(m),
            angles: angles.map(m),
            finish: Finish::parse("P:Concrete").unwrap(),
            meta: 0,
            flags: Flags::default(),
            model: Ref::None,
        }
    }

    fn close(a: Vec3, b: [f64; 3]) -> bool {
        (a.x - b[0]).abs() < 1e-9 && (a.y - b[1]).abs() < 1e-9 && (a.z - b[2]).abs() < 1e-9
    }

    #[test]
    fn box_corners_follow_seoul_rows_order() {
        let c = corners(&part(Shape::Box, [4.0, 2.0, 6.0], [0.0; 3]));
        // Corner 0: X -, Y (up) -, Z - (plan +y).
        assert!(close(c[0], [8.0, 21.0, 2.0]));
        // Corner 4 steps along X (sx), 2 along Y (sz, up), 1 along Z (plan -y).
        assert!(close(c[4], [12.0, 21.0, 2.0]));
        assert!(close(c[2], [8.0, 21.0, 8.0]));
        assert!(close(c[1], [8.0, 19.0, 2.0]));
    }

    #[test]
    fn yaw_turns_local_x_to_plan_y() {
        let c = corners(&part(Shape::Box, [4.0, 2.0, 6.0], [90.0, 0.0, 0.0]));
        let d = c[AXIS_CORNER[0]] - c[0];
        assert!(close(d, [0.0, 4.0, 0.0]));
    }

    #[test]
    fn a_wedges_full_face_is_at_plan_minus_y() {
        let c = corners(&part(Shape::Wedge, [4.0, 2.0, 6.0], [0.0; 3]));
        assert_eq!(c.len(), 6);
        assert!(c[..4].iter().all(|p| (p.y - 19.0).abs() < 1e-9));
        assert!(
            c[4..]
                .iter()
                .all(|p| (p.y - 21.0).abs() < 1e-9 && (p.z - 2.0).abs() < 1e-9)
        );
        let b = bounds(&[part(Shape::Ball, [2.0, 9.0, 9.0], [0.0; 3])]).unwrap();
        assert!(close(b.size(), [2.0, 2.0, 2.0]));
    }

    #[test]
    fn a_solid_has_the_rows_corners() {
        for shape in Shape::ALL {
            let p = part(shape, [4.0, 2.0, 6.0], [30.0, 15.0, -10.0]);
            let got = match solid_of(&p).unwrap() {
                Solid::Block(b) => b.corners(),
                Solid::Wedge(w) => w.corners(),
                other => panic!("{other:?}"),
            };
            let want = corners(&p);
            assert_eq!(got.len(), want.len(), "{shape:?}");
            for c in &want {
                assert!(got.iter().any(|g| (*g - *c).length() < CORNER_TOL), "{shape:?}: {c:?}");
            }
        }
    }

    #[test]
    fn a_member_points_from_a_to_b() {
        let (mid, len, yaw, pitch) = member_frame(Vec3::new(0.0, 0.0, 0.0), Vec3::new(0.0, 3.0, 4.0)).unwrap();
        assert!(close(mid, [0.0, 1.5, 2.0]));
        assert_eq!(len, 5.0);
        assert!((yaw - 90.0).abs() < 1e-12);
        assert!((pitch - 4f64.atan2(3.0).to_degrees()).abs() < 1e-12);
        let (_, _, yaw, pitch) = member_frame(Vec3::ZERO, Vec3::new(0.0, 0.0, -2.0)).unwrap();
        assert_eq!((yaw, pitch), (0.0, -90.0));
        assert!(member_frame(Vec3::ZERO, Vec3::ZERO).is_err());
    }
}
