//! A flat right wedge: a slab whose plan is a right triangle, written as a WedgePart pitched 90 (rows.md's transform):
//! its local `u` stands plumb (the slab's thickness), its triangular face lies in plan with legs `sy` along `v` and
//! `sz` along `w`, the right angle at `v = -sy/2, w = -sz/2` (`geom::solid::block`'s wedge, its full face at `-v`).

use geom::Vec2;
use geom::pymath::degrees;

use crate::error::SiteError;

/// A flat wedge's pitch: its `u` plumb.
pub const FLAT_PITCH: f64 = 90.0;

/// A flat wedge's row values.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FlatWedge {
    /// The plan centre (of the rect the triangle halves).
    pub centre: Vec2,
    /// `(sy, sz)`: the legs along `v` and `w`.
    pub legs: (f64, f64),
    /// The yaw.
    pub yaw: f64,
    /// The rect the triangle halves, `(cx, cy, hu, hv, yaw)`, its `u` along the `v` leg.
    pub rect: [f64; 5],
}

/// The flat wedge of the right triangle `tri`, its right angle at `tri[0]`; an error when a leg has no length or the
/// legs aren't square to each other.
pub fn flat_wedge(tri: [Vec2; 3]) -> Result<FlatWedge, SiteError> {
    let [c, p, q] = tri;
    let (mut a, mut b) = (p - c, q - c);
    let cross = a.x * b.y - a.y * b.x;
    if cross < 0.0 {
        std::mem::swap(&mut a, &mut b);
    }
    let (la, lb) = (a.length(), b.length());
    let square = a.dot(b).abs() <= poly::eps::EDGE_EPS * la * lb;
    if !(la > 0.0 && lb > 0.0 && square) {
        return Err(SiteError::Name(format!(
            "{tri:?} is no right triangle at its first corner"
        )));
    }
    // `v` along `a` and `w` a quarter turn counter-clockwise from it: at pitch 90 and yaw `y`, `v` is
    // `(-sin y, cos y)` and `w` is `(-cos y, -sin y)`.
    let yaw = degrees((-a.x).atan2(a.y));
    let centre = c + a * 0.5 + b * 0.5;
    Ok(FlatWedge {
        centre,
        legs: (la, lb),
        yaw,
        rect: [centre.x, centre.y, la / 2.0, lb / 2.0, degrees(a.y.atan2(a.x))],
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::Vec3;
    use seoul_core::rows::geometry::corners;
    use seoul_core::rows::{Finish, Flags, Part, Ref, Shape};

    fn row(w: &FlatWedge, t: f64) -> Part {
        let m = |v: f64| geom::Milli::from_f64(v).unwrap();
        Part {
            shape: Shape::Wedge,
            centre: [w.centre.x, w.centre.y, -t / 2.0].map(m),
            size: [t, w.legs.0, w.legs.1].map(m),
            angles: [w.yaw, FLAT_PITCH, 0.0].map(m),
            finish: Finish::parse("P:Stone").unwrap(),
            meta: 0,
            flags: Flags::default(),
            model: Ref::None,
        }
    }

    #[test]
    fn a_flat_wedges_corners_are_its_triangle_at_both_faces() {
        let t = 0.3;
        for tri in [
            [Vec2::new(10.0, 20.0), Vec2::new(14.0, 20.0), Vec2::new(10.0, 23.0)],
            [Vec2::new(10.0, 20.0), Vec2::new(10.0, 23.0), Vec2::new(14.0, 20.0)],
            [Vec2::new(0.0, 0.0), Vec2::new(-3.0, 3.0), Vec2::new(2.0, 2.0)],
        ] {
            let w = flat_wedge(tri).unwrap();
            let got = corners(&row(&w, t));
            for p in &got {
                let near = tri.iter().any(|q| (Vec2::new(p.x, p.y) - *q).length() < 1e-3);
                assert!(near, "{p:?} isn't over a corner of {tri:?}");
                assert!(p.z.abs() < 1e-3 || (p.z + t).abs() < 1e-3, "{p:?}");
            }
            for q in tri {
                for z in [0.0, -t] {
                    let at = Vec3::new(q.x, q.y, z);
                    assert!(
                        got.iter().any(|p| (*p - at).length() < 1e-3),
                        "{at:?} missing from {got:?}"
                    );
                }
            }
        }
        assert!(flat_wedge([Vec2::ZERO, Vec2::new(1.0, 0.0), Vec2::new(1.0, 1.0)]).is_err());
    }
}
