//! 3x3 matrices (row-major), for rotations, and Roblox's `CFrame.Angles` axis rotations.

use std::ops::Mul;

use crate::vec::Vec3;

/// A 3x3 matrix, `rows[i][j]` the entry in row i and column j.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Mat3 {
    /// The rows.
    pub rows: [[f64; 3]; 3],
}

impl Mat3 {
    /// The identity.
    pub const IDENTITY: Self = Self {
        rows: [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]],
    };

    /// The matrix whose columns are `a`, `b` and `c`.
    #[must_use]
    pub fn from_columns(a: Vec3, b: Vec3, c: Vec3) -> Self {
        Self {
            rows: [[a.x, b.x, c.x], [a.y, b.y, c.y], [a.z, b.z, c.z]],
        }
    }

    /// Column `j` (0, 1 or 2; any other index reads column 2).
    #[must_use]
    pub fn column(&self, j: usize) -> Vec3 {
        let [r0, r1, r2] = &self.rows;
        let pick = |r: &[f64; 3]| match j {
            0 => r[0],
            1 => r[1],
            _ => r[2],
        };
        Vec3::new(pick(r0), pick(r1), pick(r2))
    }

    /// The transpose (the inverse of a rotation).
    #[must_use]
    pub fn transpose(&self) -> Self {
        let [[a, b, c], [d, e, f], [g, h, i]] = self.rows;
        Self {
            rows: [[a, d, g], [b, e, h], [c, f, i]],
        }
    }

    /// The determinant.
    #[must_use]
    pub fn determinant(&self) -> f64 {
        let [[a, b, c], [d, e, f], [g, h, i]] = self.rows;
        a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    }

    /// The largest absolute difference between two matrices' entries.
    #[must_use]
    pub fn max_difference(&self, o: &Self) -> f64 {
        let mut worst: f64 = 0.0;
        for (ra, rb) in self.rows.iter().zip(o.rows.iter()) {
            for (a, b) in ra.iter().zip(rb.iter()) {
                worst = worst.max((a - b).abs());
            }
        }
        worst
    }

    /// Roblox's `CFrame.Angles(a, 0, 0)`: a right-handed rotation by `a` radians about X.
    #[must_use]
    pub fn rotation_x(a: f64) -> Self {
        let (s, c) = a.sin_cos();
        Self {
            rows: [[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]],
        }
    }

    /// Roblox's `CFrame.Angles(0, a, 0)`: a right-handed rotation by `a` radians about Y.
    #[must_use]
    pub fn rotation_y(a: f64) -> Self {
        let (s, c) = a.sin_cos();
        Self {
            rows: [[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]],
        }
    }

    /// Roblox's `CFrame.Angles(0, 0, a)`: a right-handed rotation by `a` radians about Z.
    #[must_use]
    pub fn rotation_z(a: f64) -> Self {
        let (s, c) = a.sin_cos();
        Self {
            rows: [[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]],
        }
    }
}

impl Mul for Mat3 {
    type Output = Self;
    fn mul(self, o: Self) -> Self {
        let col = [o.column(0), o.column(1), o.column(2)];
        let row = |r: [f64; 3]| {
            let v = Vec3::new(r[0], r[1], r[2]);
            [v.dot(col[0]), v.dot(col[1]), v.dot(col[2])]
        };
        let [r0, r1, r2] = self.rows;
        Self {
            rows: [row(r0), row(r1), row(r2)],
        }
    }
}

impl Mul<Vec3> for Mat3 {
    type Output = Vec3;
    fn mul(self, v: Vec3) -> Vec3 {
        let [r0, r1, r2] = self.rows;
        let dot = |r: [f64; 3]| r[0] * v.x + r[1] * v.y + r[2] * v.z;
        Vec3::new(dot(r0), dot(r1), dot(r2))
    }
}
