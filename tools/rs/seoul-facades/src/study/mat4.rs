//! Ports three.js r128's `Matrix4` as the study uses it (`_m` and `_t`, html line 272; `boxW` line 281 and `fbox` lines
//! 288 to 293): `set`, `makeTranslation`, `makeScale`, `makeRotationX`, `makeRotationY`, `makeRotationZ` and
//! `multiply`, in the operation order of the oracle harness's `Matrix4` (`oracle/harness.js`). The study mutates two
//! globals; the port returns values (`m = m.multiply(&Mat4::make_scale(w, h, d))` for `_m.multiply(_t.makeScale(w, h,
//! d))`).

/// The number of rows (and columns).
const SIZE: usize = 4;
/// The number of elements.
const LEN: usize = SIZE * SIZE;

/// A 4 x 4 matrix, column-major (three.js's `elements`: element `column * 4 + row`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Mat4(pub [f64; 16]);

impl Default for Mat4 {
    /// The identity (a new `THREE.Matrix4`).
    fn default() -> Self {
        Self::IDENTITY
    }
}

impl Mat4 {
    /// The identity (a new `THREE.Matrix4`).
    pub const IDENTITY: Mat4 = Mat4::set([
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]);

    /// `set(n11, n12, ..., n44)`: the matrix from its rows (row-major in, as three.js's argument order), stored
    /// column-major.
    pub const fn set(rows: [[f64; 4]; 4]) -> Mat4 {
        let mut e = [0.0; LEN];
        let mut r = 0;
        while r < SIZE {
            let mut c = 0;
            while c < SIZE {
                e[c * SIZE + r] = rows[r][c];
                c += 1;
            }
            r += 1;
        }
        Mat4(e)
    }

    /// `makeTranslation(x, y, z)`.
    pub const fn make_translation(x: f64, y: f64, z: f64) -> Mat4 {
        Mat4::set([
            [1.0, 0.0, 0.0, x],
            [0.0, 1.0, 0.0, y],
            [0.0, 0.0, 1.0, z],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }

    /// `makeScale(x, y, z)`.
    pub const fn make_scale(x: f64, y: f64, z: f64) -> Mat4 {
        Mat4::set([
            [x, 0.0, 0.0, 0.0],
            [0.0, y, 0.0, 0.0],
            [0.0, 0.0, z, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }

    /// `makeRotationX(theta)`, theta in radians.
    pub fn make_rotation_x(theta: f64) -> Mat4 {
        let (c, s) = (theta.cos(), theta.sin());
        Mat4::set([
            [1.0, 0.0, 0.0, 0.0],
            [0.0, c, -s, 0.0],
            [0.0, s, c, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }

    /// `makeRotationY(theta)`, theta in radians.
    pub fn make_rotation_y(theta: f64) -> Mat4 {
        let (c, s) = (theta.cos(), theta.sin());
        Mat4::set([
            [c, 0.0, s, 0.0],
            [0.0, 1.0, 0.0, 0.0],
            [-s, 0.0, c, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }

    /// `makeRotationZ(theta)`, theta in radians.
    pub fn make_rotation_z(theta: f64) -> Mat4 {
        let (c, s) = (theta.cos(), theta.sin());
        Mat4::set([
            [c, -s, 0.0, 0.0],
            [s, c, 0.0, 0.0],
            [0.0, 0.0, 1.0, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }

    /// `self.multiply(other)`: `self · other`.
    pub fn multiply(&self, other: &Mat4) -> Mat4 {
        Mat4::multiply_matrices(self, other)
    }

    /// `multiplyMatrices(a, b)`: `a · b`, each element summed from 0 over k = 0 to 3 of `a[r][k] * b[k][c]`, left to
    /// right (the harness's order).
    pub fn multiply_matrices(a: &Mat4, b: &Mat4) -> Mat4 {
        let mut e = [0.0; LEN];
        for r in 0..SIZE {
            for c in 0..SIZE {
                let mut sum = 0.0;
                for k in 0..SIZE {
                    sum += a.0[k * SIZE + r] * b.0[c * SIZE + k];
                }
                e[c * SIZE + r] = sum;
            }
        }
        Mat4(e)
    }

    /// The elements, column-major (three.js's `elements`).
    pub fn elements(&self) -> &[f64; 16] {
        &self.0
    }
}
