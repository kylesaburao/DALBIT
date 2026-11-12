//! Ports `buildPark` (html lines 693 to 768, with `gX`, `gZ`, `gbox` and `gblob` from line 687): the Sky Garden's
//! plan re-laid at the study's scale on SKY GATE's ledge, from the study's `PARK` data (line 682, cut to `data/park.json`)
//! (wave 1, package F7).

use super::Tower;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `buildPark(T)`: the park's pieces into SKY GATE's sink.
pub fn build_park(_tower: &mut Tower) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::BuildPark))
}
