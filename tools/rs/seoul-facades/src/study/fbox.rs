//! Ports `fbox` (html line 149): a box on a face, `T(u, y, d) · [Rx(pitch)] · [Rz(lean)] · [Ry(yaw)] · S(w, h, t)` on
//! the face's basis, a zero angle skipping its factor (wave 1, package F2).

use super::Tower;
use crate::names::{Mat, StudyFn};
use crate::{FacadeError, Result};

/// `fbox(T, mat, f, u, y, d, w, h, t, yaw, lean, pitch)`.
pub fn fbox(_tower: &mut Tower, _mat: Mat) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::Fbox))
}
