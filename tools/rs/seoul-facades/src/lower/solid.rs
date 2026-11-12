//! Parts in plan space: a box or a wedge by its frame, and a cut section extruded along an axis square to its plane.
//!
//! A part's local axes are the rows' plan-local `(u, v, w)` (`geom::frame`): `u` along `sx`, `v` along `sy`, `w` along
//! `sz`, with `u x v = w`. A wedge (Roblox's WedgePart) has its right angle on the `-v`, `-w` edge, its legs along
//! `+v` and `+w`, and runs the length of `u` (`seoul_core::rows::geometry::corners`).

use geom::frame::rotation_angles;
use geom::{Mat3, Vec2, Vec3};
use seoul_core::rows::Shape;

use crate::lower::limits::EPS;
use crate::lower::section::{Cut, Piece2};

/// A part's shape, centre, local axes and sizes, in plan space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Solid {
    /// Box or wedge.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The local axes `u`, `v`, `w` (unit, square, `u x v = w`).
    pub axes: [Vec3; 3],
    /// The sizes along `u`, `v` and `w` (`sx`, `sy`, `sz`).
    pub size: [f64; 3],
}

impl Solid {
    /// The row angles (yaw, pitch, roll, degrees) of its axes.
    pub fn angles(&self) -> [f64; 3] {
        let [u, v, w] = self.axes;
        let a = rotation_angles(&Mat3::from_columns(u, v, w));
        [a.yaw, a.pitch, a.roll]
    }
}

/// A box with `u` and `v` along the given unit axes (square to each other) and `w = u x v`.
pub fn cuboid(centre: Vec3, u: Vec3, v: Vec3, size: [f64; 3]) -> Solid {
    Solid {
        shape: Shape::Box,
        centre,
        axes: [u, v, u.cross(v)],
        size,
    }
}

/// A wedge: the right triangle `r`, `p`, `q` (right angle at `r`) run along the unit `axis` (square to it) from
/// `span[0]` to `span[1]` past the triangle's plane; `None` when a leg has no length.
pub fn wedge(r: Vec3, p: Vec3, q: Vec3, axis: Vec3, span: [f64; 2]) -> Option<Solid> {
    let (sy, sz) = ((p - r).length(), (q - r).length());
    let v = (p - r).normalise().ok()?;
    // Square w to v exactly; the cut gives right angles to rounding.
    let w = ((q - r) - v * (q - r).dot(v)).normalise().ok()?;
    let mid = (span[0] + span[1]) / 2.0;
    Some(Solid {
        shape: Shape::Wedge,
        centre: r + v * (sy / 2.0) + w * (sz / 2.0) + axis * mid,
        axes: [v.cross(w), v, w],
        size: [span[1] - span[0], sy, sz],
    })
}

/// A plane with an orthonormal basis: 2D section coordinates to plan space and back.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Plane {
    /// The section's origin.
    pub origin: Vec3,
    /// The first basis direction.
    pub e1: Vec3,
    /// The second, `normal x e1`.
    pub e2: Vec3,
    /// The unit normal.
    pub normal: Vec3,
}

impl Plane {
    /// The plane through `points` (Newell's normal, the points' winding giving its sense; `e1` along the first edge
    /// with length); `None` when they bound no area.
    pub fn through(points: &[Vec3]) -> Option<Self> {
        let mut nrm = Vec3::ZERO;
        for i in 0..points.len() {
            let (a, b) = (points[i], points[(i + 1) % points.len()]);
            nrm += Vec3::new(
                (a.y - b.y) * (a.z + b.z),
                (a.z - b.z) * (a.x + b.x),
                (a.x - b.x) * (a.y + b.y),
            );
        }
        let normal = nrm.normalise().ok()?;
        let origin = *points.first()?;
        let edge = points.iter().map(|p| *p - origin).find(|d| d.length() > EPS)?;
        let e1 = (edge - normal * edge.dot(normal)).normalise().ok()?;
        Some(Self {
            origin,
            e1,
            e2: normal.cross(e1),
            normal,
        })
    }

    /// A horizontal plane at `origin`, its normal up, its basis plan x and y.
    pub fn horizontal(origin: Vec3) -> Self {
        Self {
            origin,
            e1: Vec3::X,
            e2: Vec3::Y,
            normal: Vec3::Z,
        }
    }

    /// The same plane facing the other way (its normal and second basis direction turned about).
    pub fn flipped(&self) -> Self {
        Self {
            normal: -self.normal,
            e2: -self.e2,
            ..*self
        }
    }

    /// A point's section coordinates.
    pub fn local(&self, p: Vec3) -> Vec2 {
        let d = p - self.origin;
        Vec2::new(d.dot(self.e1), d.dot(self.e2))
    }

    /// A point's distance above the plane.
    pub fn height(&self, p: Vec3) -> f64 {
        (p - self.origin).dot(self.normal)
    }

    /// Section coordinates in plan space.
    pub fn at(&self, p: Vec2) -> Vec3 {
        self.origin + self.e1 * p.x + self.e2 * p.y
    }

    /// A section direction in plan space.
    pub fn dir(&self, d: Vec2) -> Vec3 {
        self.e1 * d.x + self.e2 * d.y
    }
}

/// A cut section of `plane` extruded along the plane's normal from `span[0]` to `span[1]` past it.
pub fn extrude(plane: &Plane, cut: &Cut, span: [f64; 2]) -> Vec<Solid> {
    let axis = plane.normal;
    let mid = (span[0] + span[1]) / 2.0;
    let len = span[1] - span[0];
    cut.pieces
        .iter()
        .filter_map(|piece| match *piece {
            Piece2::Rect { d, a, b } => {
                let centre2 = d * ((a[0] + a[1]) / 2.0) + d.perp() * ((b[0] + b[1]) / 2.0);
                Some(cuboid(
                    plane.at(centre2) + axis * mid,
                    axis,
                    plane.dir(d),
                    [len, a[1] - a[0], b[1] - b[0]],
                ))
            }
            Piece2::Tri { r, p, q } => wedge(plane.at(r), plane.at(p), plane.at(q), axis, span),
        })
        .collect()
}
