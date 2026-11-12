//! Ports `Tower.prototype.prism` (html line 175): a prism between two polygons, its sides as quads and its caps as fans;
//! on `glass`, four draws per side face (the texture pick, `uo`, `us`, `vo`) and the face's texture coordinates
//! (wave 1, package F2).

use super::Tower;
use super::rng::Lcg;
use crate::names::{Mat, StudyFn};
use crate::{FacadeError, Result};

impl Tower {
    /// `prism(mat, pb, pt, y0, y1, opt)`.
    pub fn prism(&mut self, _rng: &mut Lcg, _mat: Mat) -> Result<()> {
        Err(FacadeError::Unported(StudyFn::Prism))
    }
}
