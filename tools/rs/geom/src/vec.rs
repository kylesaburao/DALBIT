//! f64 vectors in plan space: x east, y north, z up (studs), as the generators write them.

use std::ops::{Add, AddAssign, Mul, Neg, Sub, SubAssign};

use crate::error::{GeomError, Result};
use crate::pymath;

/// A plan point or direction.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Vec2 {
    /// East.
    pub x: f64,
    /// North.
    pub y: f64,
}

/// A 3D point or direction (plan x, plan y, z up).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Vec3 {
    /// East.
    pub x: f64,
    /// North.
    pub y: f64,
    /// Up.
    pub z: f64,
}

impl Vec2 {
    /// The origin.
    pub const ZERO: Self = Self { x: 0.0, y: 0.0 };

    /// A vector from its parts.
    #[must_use]
    pub const fn new(x: f64, y: f64) -> Self {
        Self { x, y }
    }

    /// The dot product.
    #[must_use]
    pub fn dot(self, o: Self) -> f64 {
        self.x * o.x + self.y * o.y
    }

    /// The z part of the 3D cross product (positive when `o` is counter-clockwise of `self`).
    #[must_use]
    pub fn cross(self, o: Self) -> f64 {
        self.x * o.y - self.y * o.x
    }

    /// The length, as CPython's `math.hypot(x, y)` gives it ([`pymath::hypot`]), so a ported plan length has the
    /// Python's bits.
    #[must_use]
    pub fn length(self) -> f64 {
        pymath::hypot(self.x, self.y)
    }

    /// The unit vector along `self`; an error when its length is zero or not finite.
    pub fn normalise(self) -> Result<Self> {
        let n = self.length();
        let u = Self::new(self.x / n, self.y / n);
        if n > 0.0 && u.x.is_finite() && u.y.is_finite() {
            Ok(u)
        } else {
            Err(GeomError::ZeroLength {
                what: "Vec2::normalise",
            })
        }
    }

    /// `self` at `t = 0`, `o` at `t = 1`.
    #[must_use]
    pub fn lerp(self, o: Self, t: f64) -> Self {
        self + (o - self) * t
    }

    /// The vector turned a quarter counter-clockwise.
    #[must_use]
    pub fn perp(self) -> Self {
        Self::new(-self.y, self.x)
    }

    /// The point at height `z`.
    #[must_use]
    pub fn at_z(self, z: f64) -> Vec3 {
        Vec3::new(self.x, self.y, z)
    }
}

impl Vec3 {
    /// The origin.
    pub const ZERO: Self = Self { x: 0.0, y: 0.0, z: 0.0 };
    /// Plan +x.
    pub const X: Self = Self { x: 1.0, y: 0.0, z: 0.0 };
    /// Plan +y.
    pub const Y: Self = Self { x: 0.0, y: 1.0, z: 0.0 };
    /// Up.
    pub const Z: Self = Self { x: 0.0, y: 0.0, z: 1.0 };

    /// A vector from its parts.
    #[must_use]
    pub const fn new(x: f64, y: f64, z: f64) -> Self {
        Self { x, y, z }
    }

    /// The dot product.
    #[must_use]
    pub fn dot(self, o: Self) -> f64 {
        self.x * o.x + self.y * o.y + self.z * o.z
    }

    /// The cross product (right-handed).
    #[must_use]
    pub fn cross(self, o: Self) -> Self {
        Self::new(
            self.y * o.z - self.z * o.y,
            self.z * o.x - self.x * o.z,
            self.x * o.y - self.y * o.x,
        )
    }

    /// The squared length.
    #[must_use]
    pub fn length_squared(self) -> f64 {
        self.dot(self)
    }

    /// The length.
    #[must_use]
    pub fn length(self) -> f64 {
        self.length_squared().sqrt()
    }

    /// The distance to `o`.
    #[must_use]
    pub fn distance(self, o: Self) -> f64 {
        (self - o).length()
    }

    /// The unit vector along `self`; an error when its length is zero or not finite.
    pub fn normalise(self) -> Result<Self> {
        let n = self.length();
        let u = Self::new(self.x / n, self.y / n, self.z / n);
        if n > 0.0 && u.is_finite() {
            Ok(u)
        } else {
            Err(GeomError::ZeroLength {
                what: "Vec3::normalise",
            })
        }
    }

    /// `self` at `t = 0`, `o` at `t = 1`.
    #[must_use]
    pub fn lerp(self, o: Self, t: f64) -> Self {
        self + (o - self) * t
    }

    /// The part-wise minimum.
    #[must_use]
    pub fn min(self, o: Self) -> Self {
        Self::new(self.x.min(o.x), self.y.min(o.y), self.z.min(o.z))
    }

    /// The part-wise maximum.
    #[must_use]
    pub fn max(self, o: Self) -> Self {
        Self::new(self.x.max(o.x), self.y.max(o.y), self.z.max(o.z))
    }

    /// Whether every part is finite.
    #[must_use]
    pub fn is_finite(self) -> bool {
        self.x.is_finite() && self.y.is_finite() && self.z.is_finite()
    }

    /// The plan part (x, y).
    #[must_use]
    pub fn plan(self) -> Vec2 {
        Vec2::new(self.x, self.y)
    }

    /// The parts as an array (x, y, z).
    #[must_use]
    pub fn to_array(self) -> [f64; 3] {
        [self.x, self.y, self.z]
    }
}

macro_rules! vector_ops {
    ($t:ident, $($f:ident),+) => {
        impl Add for $t {
            type Output = Self;
            fn add(self, o: Self) -> Self {
                Self { $($f: self.$f + o.$f),+ }
            }
        }
        impl Sub for $t {
            type Output = Self;
            fn sub(self, o: Self) -> Self {
                Self { $($f: self.$f - o.$f),+ }
            }
        }
        impl Neg for $t {
            type Output = Self;
            fn neg(self) -> Self {
                Self { $($f: -self.$f),+ }
            }
        }
        impl Mul<f64> for $t {
            type Output = Self;
            fn mul(self, k: f64) -> Self {
                Self { $($f: self.$f * k),+ }
            }
        }
        impl AddAssign for $t {
            fn add_assign(&mut self, o: Self) {
                $(self.$f += o.$f;)+
            }
        }
        impl SubAssign for $t {
            fn sub_assign(&mut self, o: Self) {
                $(self.$f -= o.$f;)+
            }
        }
    };
}

vector_ops!(Vec2, x, y);
vector_ops!(Vec3, x, y, z);
