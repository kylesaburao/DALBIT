//! The curved kinds: [`Cylinder`] (Roblox's cylinder part), [`Ball`] and [`Capsule`].
//!
//! A ball and a capsule are a core (a point, a segment) grown by a radius, so their supports and distances are exact.
//! A cylinder's support is exact too; where a polyhedron is needed (SAT, `cut_linear`) it stands in as the prism with
//! [`CYLINDER_FACETS`] sides circumscribed about it, which holds the cylinder, so a keep-out made from it is never
//! smaller than the cylinder.

use std::f64::consts::PI;

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result, non_negative, positive};
use crate::frame::Frame;
use crate::solid::polyhedron::Polyhedron;
use crate::vec::Vec3;

/// The sides of a cylinder's stand-in prism.
pub const CYLINDER_FACETS: usize = 16;
/// A direction square to the cylinder's axis within this has no radial part: the support is the cap's centre.
const RADIAL_EPS: f64 = 1e-15;

/// Roblox's cylinder part: its axis the frame's local `u` (a row's `sx`), `length` long, `radius` round.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Cylinder {
    frame: Frame,
    length: f64,
    radius: f64,
}

impl Cylinder {
    /// The cylinder on this frame; an error when the length or radius isn't positive or the frame isn't finite.
    pub fn new(frame: Frame, length: f64, radius: f64) -> Result<Self> {
        if !(frame.position.is_finite() && frame.axes().iter().all(|a| a.is_finite())) {
            return Err(GeomError::NonFinite { what: "Cylinder::new" });
        }
        Ok(Self {
            frame,
            length: positive("Cylinder::new", length)?,
            radius: positive("Cylinder::new", radius)?,
        })
    }

    /// A "cyl" row's cylinder from its frame and size: length `sx`, diameter `min(sy, sz)` (rows.md).
    pub fn from_row(frame: Frame, size: Vec3) -> Result<Self> {
        Self::new(frame, size.x, size.y.min(size.z) * 0.5)
    }

    /// The frame.
    #[must_use]
    pub fn frame(&self) -> &Frame {
        &self.frame
    }

    /// The length along local `u`.
    #[must_use]
    pub fn length(&self) -> f64 {
        self.length
    }

    /// The radius.
    #[must_use]
    pub fn radius(&self) -> f64 {
        self.radius
    }

    /// The point furthest along `dir` (exact).
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let axis = self.frame.axes()[0];
        let along = dir.dot(axis);
        let cap = self.frame.position
            + axis
                * if along < 0.0 {
                    -0.5 * self.length
                } else {
                    0.5 * self.length
                };
        let radial = dir - axis * along;
        let r = radial.length();
        if r <= RADIAL_EPS * dir.length() {
            cap
        } else {
            cap + radial * (self.radius / r)
        }
    }

    /// The bounding box (exact: each cap disc's extent per axis).
    pub fn aabb(&self) -> Result<Aabb3> {
        let axis = self.frame.axes()[0];
        let half = axis * (0.5 * self.length);
        let disc = |a: f64| self.radius * (1.0 - a * a).max(0.0).sqrt();
        let reach = Vec3::new(disc(axis.x), disc(axis.y), disc(axis.z));
        let ends = [self.frame.position - half, self.frame.position + half];
        let lo = ends[0].min(ends[1]) - reach;
        let hi = ends[0].max(ends[1]) + reach;
        Aabb3::new(lo, hi)
    }

    /// The circumscribed prism with [`CYLINDER_FACETS`] sides (module doc).
    pub fn polyhedron(&self) -> Result<Polyhedron> {
        #[allow(clippy::cast_precision_loss)]
        let n = CYLINDER_FACETS as f64;
        let reach = self.radius / (PI / n).cos();
        let mut vertices = Vec::with_capacity(2 * CYLINDER_FACETS);
        for end in [-0.5, 0.5] {
            for k in 0..CYLINDER_FACETS {
                #[allow(clippy::cast_precision_loss)]
                let a = 2.0 * PI * (k as f64) / n;
                let local = Vec3::new(end * self.length, reach * a.cos(), reach * a.sin());
                vertices.push(self.frame.point_to_world(local));
            }
        }
        let mut faces = vec![
            (0..CYLINDER_FACETS).collect::<Vec<_>>(),
            (CYLINDER_FACETS..2 * CYLINDER_FACETS).collect(),
        ];
        for k in 0..CYLINDER_FACETS {
            let next = (k + 1) % CYLINDER_FACETS;
            faces.push(vec![k, next, CYLINDER_FACETS + next, CYLINDER_FACETS + k]);
        }
        Polyhedron::from_faces(vertices, &faces)
    }

    /// The cylinder grown by `clearance` on its radius and at each end (a superset of it grown by a ball).
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        let c = non_negative("Cylinder::inflate", clearance)?;
        Self::new(self.frame, self.length + 2.0 * c, self.radius + c)
    }
}

/// A ball: a centre and a radius.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Ball {
    centre: Vec3,
    radius: f64,
}

impl Ball {
    /// The ball; an error when the radius isn't positive or the centre isn't finite.
    pub fn new(centre: Vec3, radius: f64) -> Result<Self> {
        if !centre.is_finite() {
            return Err(GeomError::NonFinite { what: "Ball::new" });
        }
        Ok(Self {
            centre,
            radius: positive("Ball::new", radius)?,
        })
    }

    /// The centre (the core).
    #[must_use]
    pub fn centre(&self) -> Vec3 {
        self.centre
    }

    /// The radius.
    #[must_use]
    pub fn radius(&self) -> f64 {
        self.radius
    }

    /// The ball grown by `clearance` (exact).
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        Self::new(self.centre, self.radius + non_negative("Ball::inflate", clearance)?)
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        let r = Vec3::new(self.radius, self.radius, self.radius);
        Aabb3::new(self.centre - r, self.centre + r)
    }
}

/// A capsule: the segment from `a` to `b` grown by `radius` (`a == b` is a ball).
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Capsule {
    a: Vec3,
    b: Vec3,
    radius: f64,
}

impl Capsule {
    /// The capsule; an error when the radius isn't positive or an end isn't finite.
    pub fn new(a: Vec3, b: Vec3, radius: f64) -> Result<Self> {
        if !(a.is_finite() && b.is_finite()) {
            return Err(GeomError::NonFinite { what: "Capsule::new" });
        }
        Ok(Self {
            a,
            b,
            radius: positive("Capsule::new", radius)?,
        })
    }

    /// The segment's ends (the core).
    #[must_use]
    pub fn ends(&self) -> (Vec3, Vec3) {
        (self.a, self.b)
    }

    /// The radius.
    #[must_use]
    pub fn radius(&self) -> f64 {
        self.radius
    }

    /// The core's point furthest along `dir` (`a` on a tie).
    #[must_use]
    pub fn core_support(&self, dir: Vec3) -> Vec3 {
        if (self.b - self.a).dot(dir) > 0.0 {
            self.b
        } else {
            self.a
        }
    }

    /// The capsule grown by `clearance` (exact).
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        Self::new(
            self.a,
            self.b,
            self.radius + non_negative("Capsule::inflate", clearance)?,
        )
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        let r = Vec3::new(self.radius, self.radius, self.radius);
        Aabb3::new(self.a.min(self.b) - r, self.a.max(self.b) + r)
    }
}
