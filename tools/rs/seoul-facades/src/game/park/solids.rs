//! Parts in the study's frame (y up), before placement: what the park's rebuilt pieces (`planting::stems`,
//! [`super::stones`], [`super::jeongja`]) and the garden detail (`game::garden_fit`) are made of. A [`Local`] has the
//! lowering's local axes (`lower::solid`: `u` along `sx`, `v` along `sy`, `w` along `sz`, `u x v = w`); a Cylinder's
//! axis is its `u`, a wedge's right angle is on its `-v`, `-w` edge. [`Local::placed`] puts it in plan space by the
//! tower's [`Placement`].

use geom::Vec3;
use seoul_core::rows::Shape;

use crate::lower::Placement;
use crate::lower::solid::{Solid, wedge};

/// One part in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Local {
    /// Its shape.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The local axes `u`, `v`, `w` (unit, square, `u x v = w`).
    pub axes: [Vec3; 3],
    /// The sizes along `u`, `v` and `w`.
    pub size: [f64; 3],
}

impl Local {
    /// It in plan space.
    pub fn placed(&self, place: &Placement) -> Solid {
        Solid {
            shape: self.shape,
            centre: place.point(self.centre.to_array()),
            axes: self.axes.map(|a| place.vector(a.to_array())),
            size: self.size,
        }
    }

    /// The box from `lo` to `hi`, square to the study's axes: `u` along x, `v` along -z, `w` up (as the lowering's
    /// boxes, `lower::boxes`).
    pub fn upright(lo: [f64; 3], hi: [f64; 3]) -> Self {
        let centre = Vec3::new((lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0, (lo[2] + hi[2]) / 2.0);
        Self::turned(centre, 0.0, [hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]])
    }

    /// A level box at `centre` turned `yaw` radians about the vertical (from the study's x toward its z): `size` is
    /// along its turned x, across, and up.
    pub fn turned(centre: Vec3, yaw: f64, size: [f64; 3]) -> Self {
        let (s, c) = yaw.sin_cos();
        let u = Vec3::new(c, 0.0, s);
        Self {
            shape: Shape::Box,
            centre,
            axes: [u, Vec3::Y.cross(u), Vec3::Y],
            size,
        }
    }

    /// A level box at `centre` whose `v` (a Seat's look, a light's `Front`) is the ground direction `facing`: `size` is
    /// across it, along it, and up.
    pub fn facing(centre: Vec3, facing: Vec3, size: [f64; 3]) -> Self {
        Self {
            shape: Shape::Box,
            centre,
            axes: [facing.cross(Vec3::Y), facing, Vec3::Y],
            size,
        }
    }

    /// A round bar (a Cylinder) `across` in diameter from `from` to `to`; `None` when they meet.
    pub fn tube(from: Vec3, to: Vec3, across: f64) -> Option<Self> {
        Self::bar(from, to, [across, across]).map(|bar| Self {
            shape: Shape::Cyl,
            ..bar
        })
    }

    /// A bar from `from` to `to`, `section[0]` across the ground square to its run and `section[1]` the other way
    /// (up, for a level bar); `None` when they meet.
    pub fn bar(from: Vec3, to: Vec3, section: [f64; 2]) -> Option<Self> {
        let d = to - from;
        let u = d.normalise().ok()?;
        // Across the ground, square to the run; an upright bar takes the study's x.
        let v = Vec3::Y.cross(u).normalise().unwrap_or(Vec3::X);
        Some(Self {
            shape: Shape::Box,
            centre: (from + to) * 0.5,
            axes: [u, v, u.cross(v)],
            size: [d.length(), section[0], section[1]],
        })
    }

    /// An upright Cylinder at `centre`, `across` in diameter and `tall` high.
    pub fn disc(centre: Vec3, across: f64, tall: f64) -> Self {
        Self {
            shape: Shape::Cyl,
            centre,
            axes: [Vec3::Y, Vec3::X, Vec3::Y.cross(Vec3::X)],
            size: [tall, across, across],
        }
    }

    /// A Ball `across` in diameter at `centre`.
    pub fn ball(centre: Vec3, across: f64) -> Self {
        Self {
            shape: Shape::Ball,
            centre,
            axes: [Vec3::X, Vec3::Y, Vec3::Z],
            size: [across; 3],
        }
    }

    /// A wedge: the right triangle `r`, `p`, `q` (right angle at `r`) run `run` long along the unit `axis` (square to
    /// it), centred on the triangle's plane; `None` when a leg has no length.
    pub fn wedge(r: Vec3, p: Vec3, q: Vec3, axis: Vec3, run: f64) -> Option<Self> {
        let Solid {
            shape,
            centre,
            axes,
            size,
        } = wedge(r, p, q, axis, [-run / 2.0, run / 2.0])?;
        Some(Self {
            shape,
            centre,
            axes,
            size,
        })
    }
}
