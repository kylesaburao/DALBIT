//! Ports three.js r128's `Matrix4` as the study uses it (`_m` and `_t`, html line 134): `set`, `makeTranslation`,
//! `makeScale`, `makeRotationX`, `makeRotationY`, `makeRotationZ` and `multiply`, in three.js's operation order
//! (wave 1, package F1).

use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// A 4 x 4 matrix, column-major (three.js's `elements`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Mat4(pub [f64; 16]);

impl Mat4 {
    /// `self · other` (three.js's `multiply`).
    pub fn multiply(&self, _other: &Mat4) -> Result<Mat4> {
        Err(FacadeError::Unported(StudyFn::Matrix4))
    }
}
