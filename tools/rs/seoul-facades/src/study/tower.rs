//! Ports the sink's pushes (html lines 135 to 147): `Tower.prototype.bb`, `tb`, `push` (line 138, the box under the
//! current matrix), `boxW`, `blob` and `tree`, each raising `count` as the study does (wave 1, package F2).

use super::Tower;
use super::mat4::Mat4;
use crate::names::{Mat, StudyFn};
use crate::{FacadeError, Result};

impl Tower {
    /// `push(mat)`: a box of `mat` under the matrix `m`.
    pub fn push(&mut self, _mat: Mat, _m: &Mat4) -> Result<()> {
        Err(FacadeError::Unported(StudyFn::TowerPush))
    }
}
