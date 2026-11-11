//! Axis-aligned boxes in plan space.

use crate::error::{GeomError, Result, finite};
use crate::vec::Vec3;

/// A closed axis-aligned box: every point with `min <= p <= max` on each axis. Its corners are finite and `min <= max`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Aabb3 {
    min: Vec3,
    max: Vec3,
}

impl Aabb3 {
    /// The box from `min` to `max`; an error when a part isn't finite or a minimum exceeds its maximum.
    pub fn new(min: Vec3, max: Vec3) -> Result<Self> {
        if !(min.is_finite() && max.is_finite()) {
            return Err(GeomError::NonFinite { what: "Aabb3::new" });
        }
        if min.x > max.x || min.y > max.y || min.z > max.z {
            return Err(GeomError::InvertedAabb);
        }
        Ok(Self { min, max })
    }

    /// The least box holding every point; an error when there are none or one isn't finite.
    pub fn from_points(points: &[Vec3]) -> Result<Self> {
        let (first, rest) = points.split_first().ok_or(GeomError::Degenerate {
            what: "Aabb3::from_points",
        })?;
        let (lo, hi) = rest
            .iter()
            .fold((*first, *first), |(lo, hi), p| (lo.min(*p), hi.max(*p)));
        Self::new(lo, hi)
    }

    /// The low corner.
    #[must_use]
    pub fn min(&self) -> Vec3 {
        self.min
    }

    /// The high corner.
    #[must_use]
    pub fn max(&self) -> Vec3 {
        self.max
    }

    /// The centre.
    #[must_use]
    pub fn centre(&self) -> Vec3 {
        self.min.lerp(self.max, 0.5)
    }

    /// The size on each axis.
    #[must_use]
    pub fn size(&self) -> Vec3 {
        self.max - self.min
    }

    /// The least box holding both.
    #[must_use]
    pub fn union(&self, o: &Self) -> Self {
        Self {
            min: self.min.min(o.min),
            max: self.max.max(o.max),
        }
    }

    /// Whether the boxes share a point (touching faces count).
    #[must_use]
    pub fn intersects(&self, o: &Self) -> bool {
        self.min.x <= o.max.x
            && o.min.x <= self.max.x
            && self.min.y <= o.max.y
            && o.min.y <= self.max.y
            && self.min.z <= o.max.z
            && o.min.z <= self.max.z
    }

    /// Whether the point is in the box (its faces included).
    #[must_use]
    pub fn contains_point(&self, p: Vec3) -> bool {
        self.min.x <= p.x
            && p.x <= self.max.x
            && self.min.y <= p.y
            && p.y <= self.max.y
            && self.min.z <= p.z
            && p.z <= self.max.z
    }

    /// Whether `o` lies wholly in this box (faces included).
    #[must_use]
    pub fn contains(&self, o: &Self) -> bool {
        self.contains_point(o.min) && self.contains_point(o.max)
    }

    /// The box grown by `margin` on every side (shrunk when negative); an error when `margin` isn't finite or a
    /// shrink would invert the box.
    pub fn expand(&self, margin: f64) -> Result<Self> {
        let m = Vec3::new(1.0, 1.0, 1.0) * finite("Aabb3::expand", margin)?;
        Self::new(self.min - m, self.max + m)
    }

    /// The volume.
    #[must_use]
    pub fn volume(&self) -> f64 {
        let s = self.size();
        s.x * s.y * s.z
    }
}
