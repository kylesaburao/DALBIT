//! Ports the study's random numbers: `rnd` (html line 77), a 32-bit linear congruential generator over one global seed
//! (set at line 76), which the lit-room textures draw from first, then the towers in the build order (wave 1, package
//! F1).

use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// The study's generator: its state is the global `seed`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Lcg(pub u32);

impl Lcg {
    /// The next number in [0, 1), advancing the seed (`rnd`).
    pub fn rnd(&mut self) -> Result<f64> {
        Err(FacadeError::Unported(StudyFn::Rnd))
    }
}
