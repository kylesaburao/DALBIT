//! Ports `ceilingArt` (html lines 1013 to 1038): the Sky Garden's ceiling painting on the lintel's underside, one-stud
//! tiles in the painting's palette from the study's `CEIL` run-length data (line 927, cut to `data/ceil.rle`)
//! (wave 1, package F7).

use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `ceilingArt()`: the painting's tile grid.
pub fn ceiling_art() -> Result<()> {
    Err(FacadeError::Unported(StudyFn::CeilingArt))
}
