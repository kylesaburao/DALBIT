//! Ports the study's shared facade pieces (html lines 227 to 341), one module per helper as its package adds them:
//! `eaveProf`, `lipProf`, `railProf`, `band`, `bracket`, `hbar`, `vbar`, `vline`, `frameBars`, `diagBars`, `gridBars`,
//! `ajaCell`, `louvres`, `loggia`, `glassSlices`, `collar` (line 305), `seal` and `plantTerrace` (wave 1, package F3).

use super::Tower;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `collar(T, poly)`: the stone base collar with its piers, X accents, oak band and giwa eave.
pub fn collar(_tower: &mut Tower) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::Collar))
}
