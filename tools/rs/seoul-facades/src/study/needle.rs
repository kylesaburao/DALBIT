//! Ports `buildNeedle` (html lines 456 to 565): NEEDLE's twenty courses of stone piers feathering at each pagoda tier,
//! its fins, crown octagons, finial and seal (wave 1, package F5).

use super::Tower;
use super::rng::Lcg;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `buildNeedle(T)`, drawing from `rng` (NEEDLE's start seed).
pub fn build_needle(_rng: &mut Lcg) -> Result<Tower> {
    Err(FacadeError::Unported(StudyFn::BuildNeedle))
}
