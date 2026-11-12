//! Ports `quad` (html line 158): two triangles p0, p1, p2 and p0, p2, p3 with one normal (a zero-area quad keeps its
//! triangles) and, on the glass keys, their texture coordinates (wave 1, package F2).

use super::Tower;
use crate::names::{Mat, StudyFn};
use crate::{FacadeError, Result};

/// `quad(tb(mat), p0, p1, p2, p3, uvs)`.
pub fn quad(_tower: &mut Tower, _mat: Mat) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::Quad))
}
