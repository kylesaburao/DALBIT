//! Ports `litCells` (html line 1064, which `litTexture` at line 1077 calls) and the three `litTexture` calls (`LIT`,
//! lines 1094 to 1098): the lit-room cell grids (each cell lit or not, its tone and its blind), which draw from the
//! random sequence before any tower (wave 1, package F8). Its oracle is `tests/fixtures/rooms.json`, cross-checked
//! against the study's own grids (its export's `lit.json`).

use super::rng::Lcg;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// The three `litTexture` calls in order, drawing from `rng` (the study's first seed).
pub fn lit_textures(_rng: &mut Lcg) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::LitTexture))
}
