//! What GJK reads of a solid, for a plain [`Solid`] (worked out per call) and a [`Prepared`] one (held).

use std::borrow::Cow;

use crate::aabb::Aabb3;
use crate::error::Result;
use crate::prepared::Prepared;
use crate::solid::{Polyhedron, Solid};
use crate::vec::Vec3;

/// A convex solid as GJK and its overlap fallback read it.
pub(crate) trait Convex {
    /// [`Solid::core_support`].
    fn core_support(&self, dir: Vec3) -> Vec3;
    /// [`Solid::margin`].
    fn margin(&self) -> f64;
    /// [`Solid::aabb`].
    fn bounds(&self) -> Result<Aabb3>;
    /// [`Solid::bounding_polyhedron`].
    fn holding(&self) -> Result<Cow<'_, Polyhedron>>;
    /// [`Solid::is_exact_polyhedron`].
    fn exact(&self) -> bool;
}

impl Convex for Solid {
    fn core_support(&self, dir: Vec3) -> Vec3 {
        Solid::core_support(self, dir)
    }

    fn margin(&self) -> f64 {
        Solid::margin(self)
    }

    fn bounds(&self) -> Result<Aabb3> {
        self.aabb()
    }

    fn holding(&self) -> Result<Cow<'_, Polyhedron>> {
        Ok(Cow::Owned(self.bounding_polyhedron()?))
    }

    fn exact(&self) -> bool {
        self.is_exact_polyhedron()
    }
}

impl Convex for Prepared {
    fn core_support(&self, dir: Vec3) -> Vec3 {
        Prepared::core_support(self, dir)
    }

    fn margin(&self) -> f64 {
        self.solid().margin()
    }

    fn bounds(&self) -> Result<Aabb3> {
        Ok(*self.aabb())
    }

    fn holding(&self) -> Result<Cow<'_, Polyhedron>> {
        Ok(Cow::Borrowed(self.bounding_polyhedron()))
    }

    fn exact(&self) -> bool {
        self.solid().is_exact_polyhedron()
    }
}
