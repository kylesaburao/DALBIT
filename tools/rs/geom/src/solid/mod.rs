//! The solid kinds and what every kind answers: its support (the point furthest along a direction), its bounding box,
//! a polyhedron for SAT and `cut_linear`, its core and margin for GJK, and its growth by a clearance.
//!
//! [`Solid::inflate`] never gives a keep-out smaller than the solid grown by a ball of the clearance:
//! - exact: a [`Ball`] or [`Capsule`] grows its radius;
//! - conservative (a superset, larger only near edges and corners): a [`Block`] grows its half-sizes, a [`Cylinder`]
//!   its radius and each end, a [`Prism`] moves each side and its top and bottom out (mitred corners), and a
//!   [`ConvexHull`] or [`Wedge`] moves every face plane out (the polytope those planes bound, a [`ConvexHull`]).

pub mod block;
pub mod hull;
pub mod polyhedron;
pub mod prism;
pub mod round;
pub mod triangle;

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result, non_negative};
use crate::frame::Frame;
use crate::mat3::Mat3;
use crate::vec::Vec3;
pub use block::{Block, Wedge};
pub use polyhedron::{Face, Polyhedron};
pub use prism::Prism;
pub use round::{Ball, CYLINDER_FACETS, Capsule, Cylinder};

/// A convex hull: a polyhedron built from points ([`hull::hull`]), from planes or from known faces.
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct ConvexHull {
    poly: Polyhedron,
}

impl ConvexHull {
    /// The hull of the points ([`hull::hull`]).
    pub fn from_points(points: &[Vec3]) -> Result<Self> {
        Ok(Self {
            poly: hull::hull(points)?,
        })
    }

    /// The hull that is this polyhedron.
    #[must_use]
    pub fn from_polyhedron(poly: Polyhedron) -> Self {
        Self { poly }
    }

    /// The polyhedron.
    #[must_use]
    pub fn polyhedron(&self) -> &Polyhedron {
        &self.poly
    }
}

/// One solid of any kind.
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub enum Solid {
    /// An oriented box.
    Block(Block),
    /// A wedge.
    Wedge(Wedge),
    /// Roblox's cylinder.
    Cylinder(Cylinder),
    /// A ball.
    Ball(Ball),
    /// A convex hull.
    Hull(ConvexHull),
    /// A convex plan polygon times a z range.
    Prism(Prism),
    /// A segment grown by a radius.
    Capsule(Capsule),
}

impl Solid {
    /// The point furthest along `dir` (exact for every kind).
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let unit = dir.normalise().unwrap_or(Vec3::ZERO);
        match self {
            Self::Ball(b) => b.centre() + unit * b.radius(),
            Self::Capsule(c) => c.core_support(dir) + unit * c.radius(),
            _ => self.core_support(dir),
        }
    }

    /// The point of the core furthest along `dir`: the whole solid for a flat-faced kind and a cylinder, the centre of
    /// a ball and the segment of a capsule ([`Solid::margin`] is what grows the core into the solid).
    #[must_use]
    pub fn core_support(&self, dir: Vec3) -> Vec3 {
        match self {
            Self::Block(b) => b.support(dir),
            Self::Wedge(w) => w.support(dir),
            Self::Cylinder(c) => c.support(dir),
            Self::Ball(b) => b.centre(),
            Self::Hull(h) => h.poly.support(dir),
            Self::Prism(p) => p.support(dir),
            Self::Capsule(c) => c.core_support(dir),
        }
    }

    /// The radius a ball or capsule grows its core by; 0 for the other kinds.
    #[must_use]
    pub fn margin(&self) -> f64 {
        match self {
            Self::Ball(b) => b.radius(),
            Self::Capsule(c) => c.radius(),
            _ => 0.0,
        }
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        match self {
            Self::Block(b) => b.aabb(),
            Self::Wedge(w) => w.aabb(),
            Self::Cylinder(c) => c.aabb(),
            Self::Ball(b) => b.aabb(),
            Self::Hull(h) => h.poly.aabb(),
            Self::Prism(p) => p.aabb(),
            Self::Capsule(c) => c.aabb(),
        }
    }

    /// Whether [`Solid::polyhedron`] is the solid itself (a block, wedge, hull or prism).
    #[must_use]
    pub fn is_exact_polyhedron(&self) -> bool {
        matches!(self, Self::Block(_) | Self::Wedge(_) | Self::Hull(_) | Self::Prism(_))
    }

    /// The solid as a polyhedron for SAT: exact for a block, wedge, hull or prism, and a cylinder's circumscribed
    /// prism ([`CYLINDER_FACETS`] sides, holding it). An error for a ball or capsule ([`Solid::bounding_polyhedron`]
    /// takes them).
    pub fn polyhedron(&self) -> Result<Polyhedron> {
        match self {
            Self::Block(b) => b.polyhedron(),
            Self::Wedge(w) => w.polyhedron(),
            Self::Cylinder(c) => c.polyhedron(),
            Self::Hull(h) => Ok(h.poly.clone()),
            Self::Prism(p) => p.polyhedron(),
            Self::Ball(_) | Self::Capsule(_) => Err(GeomError::NotPolyhedral {
                what: "Solid::polyhedron",
            }),
        }
    }

    /// A polyhedron holding the solid: [`Solid::polyhedron`], or for a ball its axis-aligned cube and for a capsule the
    /// box along its segment, each just holding it.
    pub fn bounding_polyhedron(&self) -> Result<Polyhedron> {
        match self {
            Self::Ball(b) => {
                let d = 2.0 * b.radius();
                Block::new(Frame::IDENTITY.moved_to(b.centre()), Vec3::new(d, d, d))?.polyhedron()
            }
            Self::Capsule(c) => capsule_box(c)?.polyhedron(),
            _ => self.polyhedron(),
        }
    }

    /// The solid grown by `clearance` (the module doc says which kinds are exact and which conservative). An error when
    /// the clearance is negative or not finite.
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        let c = non_negative("Solid::inflate", clearance)?;
        Ok(match self {
            Self::Block(b) => Self::Block(b.inflate(c)?),
            Self::Cylinder(k) => Self::Cylinder(k.inflate(c)?),
            Self::Ball(b) => Self::Ball(b.inflate(c)?),
            Self::Capsule(k) => Self::Capsule(k.inflate(c)?),
            Self::Prism(p) => Self::Prism(p.inflate(c)?),
            Self::Wedge(_) | Self::Hull(_) => {
                Self::Hull(ConvexHull::from_polyhedron(hull::offset_faces(&self.polyhedron()?, c)?))
            }
        })
    }
}

/// The box just holding a capsule: along its segment (any square axes for a ball-like capsule).
fn capsule_box(c: &Capsule) -> Result<Block> {
    let (a, b) = c.ends();
    let r = c.radius();
    let length = a.distance(b);
    let u = (b - a).normalise().unwrap_or(Vec3::X);
    let helper = if u.z.abs() < u.x.abs().max(u.y.abs()) {
        Vec3::Z
    } else {
        Vec3::X
    };
    let w = (helper - u * helper.dot(u)).normalise()?;
    let frame = Frame {
        position: a.lerp(b, 0.5),
        rotation: Mat3::from_columns(u, w.cross(u), w),
    };
    Block::new(frame, Vec3::new(length + 2.0 * r, 2.0 * r, 2.0 * r))
}
