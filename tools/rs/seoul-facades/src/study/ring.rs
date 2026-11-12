//! Ports `Tower.prototype.ring` (html line 197): a tube of a 4-point profile along a polygon's edges, with mitred ends
//! and quadratic corner lifts over `liftLen` (wave 1, package F2).

use super::Tower;
use crate::names::{Mat, StudyFn};
use crate::{FacadeError, Result};

impl Tower {
    /// `ring(mat, poly, y, prof, liftLen)`.
    pub fn ring(&mut self, _mat: Mat) -> Result<()> {
        Err(FacadeError::Unported(StudyFn::Ring))
    }
}
