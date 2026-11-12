//! Ports `buildGust` (html lines 343 to 455): GUST's four turned blocks under stone eaves, bronze blades leaning one
//! way then the other, its junction storey and seal (wave 1, package F4).

use super::Tower;
use super::rng::Lcg;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `buildGust(T)`, drawing from `rng` (GUST's start seed).
pub fn build_gust(_rng: &mut Lcg) -> Result<Tower> {
    Err(FacadeError::Unported(StudyFn::BuildGust))
}
