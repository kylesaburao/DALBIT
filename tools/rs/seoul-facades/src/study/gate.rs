//! Ports `buildGate` (html lines 566 to 680): SKY GATE's deep frames, its legs, lintel, six terraces and seal; it calls
//! `buildPark` ([`super::park`]) and `ceilingArt` ([`super::ceiling`]) (wave 1, package F6).

use super::Tower;
use super::rng::Lcg;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `buildGate(T)`, drawing from `rng` (SKY GATE's start seed).
pub fn build_gate(_rng: &mut Lcg) -> Result<Tower> {
    Err(FacadeError::Unported(StudyFn::BuildGate))
}
