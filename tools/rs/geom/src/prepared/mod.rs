//! Prepared solids: a [`Solid`] with what every overlap and proximity test reads of it worked out once, so a candidate
//! tested against many keep-outs (or a keep-out tested by many candidates) pays for its polyhedron, axes and bounds a
//! single time.
//!
//! A [`Prepared`] holds the solid, its bounding box, the polyhedron SAT reads (a block, wedge, hull or prism itself, a
//! cylinder's circumscribed prism, and for a ball or capsule [`Solid::bounding_polyhedron`]'s box, which only GJK's
//! fallback reads), that polyhedron's face axes and edge directions, and for a block its frame and half-sizes (the box
//! path below).
//!
//! [`overlap_prepared`] is [`crate::sat::overlap_solids`] on prepared solids: the same bounding-box test against `tol`,
//! the same axes in the same order (a's face axes, b's, then the edge cross products, each once up to sign), the same
//! touching tolerance and the same [`Overlap`]. It never allocates while the pair has at most [`INLINE_AXES`] distinct
//! cross products (a box or wedge against a box or wedge). A block's span on an axis is its centre's projection plus its
//! half-sizes times its axes' reach, instead of a pass over its eight corners: two blocks are tested on their fixed 15
//! axes (3 + 3 face normals, 9 edge cross products) with no allocation. Every other span is the polyhedron's, so a pair
//! with no block gives `overlap_solids`' bits, and a pair with one differs from it only by rounding in a span's last
//! bits.
//!
//! [`crate::gjk::proximity_prepared`] is [`crate::gjk::proximity`] on prepared solids (it reads only supports, the
//! bounding box and the stand-in polyhedra, all held here).
//!
//! With the `serde` feature a prepared solid encodes as its solid alone and is prepared again on decode.

mod axes;

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result, non_negative};
use crate::sat::Overlap;
use crate::solid::{Polyhedron, Solid};
use crate::vec::Vec3;
use axes::least;

/// Cross products a pair keeps without allocating: a wedge's four edge directions squared, the most two wedges give.
pub const INLINE_AXES: usize = 16;

/// A block's frame and half-sizes, for its span by projection.
#[derive(Clone, Copy, Debug, PartialEq)]
struct BoxSpan {
    centre: Vec3,
    axes: [Vec3; 3],
    half: Vec3,
}

impl BoxSpan {
    /// The least and greatest `axis . p` over the box.
    fn span(&self, axis: Vec3) -> (f64, f64) {
        let [u, v, w] = self.axes;
        let c = self.centre.dot(axis);
        let r = self.half.x * u.dot(axis).abs() + self.half.y * v.dot(axis).abs() + self.half.z * w.dot(axis).abs();
        (c - r, c + r)
    }
}

/// A solid prepared for repeated tests (module doc).
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(
    feature = "serde",
    derive(serde::Serialize, serde::Deserialize),
    serde(try_from = "Solid", into = "Solid")
)]
pub struct Prepared {
    solid: Solid,
    aabb: Aabb3,
    poly: Polyhedron,
    poly_aabb: Aabb3,
    face_axes: Vec<Vec3>,
    edge_dirs: Vec<Vec3>,
    boxed: Option<BoxSpan>,
}

impl Prepared {
    /// The solid prepared: its bounds, polyhedron, axes and (for a block) its box span. An error when its bounds or
    /// polyhedron can't be built.
    pub fn new(solid: &Solid) -> Result<Self> {
        let poly = solid.bounding_polyhedron()?;
        let boxed = match solid {
            Solid::Block(b) => Some(BoxSpan {
                centre: b.frame().position,
                axes: b.frame().axes(),
                half: b.half(),
            }),
            _ => None,
        };
        Ok(Self {
            aabb: solid.aabb()?,
            poly_aabb: poly.aabb()?,
            face_axes: poly.face_axes(),
            edge_dirs: poly.edge_directions(),
            poly,
            boxed,
            solid: solid.clone(),
        })
    }

    /// The solid.
    #[must_use]
    pub fn solid(&self) -> &Solid {
        &self.solid
    }

    /// The solid's bounding box ([`Solid::aabb`]).
    #[must_use]
    pub fn aabb(&self) -> &Aabb3 {
        &self.aabb
    }

    /// The polyhedron holding the solid ([`Solid::bounding_polyhedron`]): the solid itself for a block, wedge, hull or
    /// prism, a cylinder's circumscribed prism, a ball's or capsule's box.
    #[must_use]
    pub fn bounding_polyhedron(&self) -> &Polyhedron {
        &self.poly
    }

    /// Whether the solid has a polyhedron for SAT ([`Solid::polyhedron`]): every kind but a ball or capsule.
    #[must_use]
    pub fn is_faced(&self) -> bool {
        !matches!(self.solid, Solid::Ball(_) | Solid::Capsule(_))
    }

    /// Whether it is a block, tested by projection (module doc).
    #[must_use]
    pub fn is_box(&self) -> bool {
        self.boxed.is_some()
    }

    /// The polyhedron's face axes ([`Polyhedron::face_axes`]).
    #[must_use]
    pub fn face_axes(&self) -> &[Vec3] {
        &self.face_axes
    }

    /// The polyhedron's edge directions ([`Polyhedron::edge_directions`]).
    #[must_use]
    pub fn edge_directions(&self) -> &[Vec3] {
        &self.edge_dirs
    }

    /// The least and greatest `axis . p` over the solid's polyhedron (a block's by projection).
    #[must_use]
    pub fn span(&self, axis: Vec3) -> (f64, f64) {
        match &self.boxed {
            Some(b) => b.span(axis),
            None => self.poly.span(axis),
        }
    }

    /// Whether the two polyhedra's bounding boxes overlap by at most `tol` on some plan axis: [`overlap_prepared`]'s
    /// first test, so such a pair is never an overlap.
    #[must_use]
    pub fn bounds_apart(&self, other: &Self, tol: f64) -> bool {
        let (a, b) = (&self.poly_aabb, &other.poly_aabb);
        [Vec3::X, Vec3::Y, Vec3::Z].into_iter().any(|axis| {
            let (a0, a1) = (a.min().dot(axis), a.max().dot(axis));
            let (b0, b1) = (b.min().dot(axis), b.max().dot(axis));
            a1.min(b1) - a0.max(b0) <= tol
        })
    }

    /// The solid's core support ([`Solid::core_support`]); a wedge's from its held corners, with no allocation.
    pub(crate) fn core_support(&self, dir: Vec3) -> Vec3 {
        match self.solid {
            Solid::Wedge(_) => self.poly.support(dir),
            _ => self.solid.core_support(dir),
        }
    }
}

impl TryFrom<Solid> for Prepared {
    type Error = GeomError;

    fn try_from(solid: Solid) -> Result<Self> {
        Self::new(&solid)
    }
}

impl From<Prepared> for Solid {
    fn from(p: Prepared) -> Self {
        p.solid
    }
}

/// [`crate::sat::overlap_solids`] on prepared solids (module doc): the overlap deeper than `tol`, or `None` when they
/// are apart or only touch. An error for a ball or capsule, or when `tol` is negative or not finite.
pub fn overlap_prepared(a: &Prepared, b: &Prepared, tol: f64) -> Result<Option<Overlap>> {
    for p in [a, b] {
        if !p.is_faced() {
            return Err(GeomError::NotPolyhedral {
                what: "overlap_prepared",
            });
        }
    }
    let tol = non_negative("sat::overlap", tol)?;
    if a.bounds_apart(b, tol) {
        return Ok(None);
    }
    Ok(least(a, b, tol))
}
