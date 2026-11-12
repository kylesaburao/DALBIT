//! Ports the study's shared facade pieces (html lines 342 to 520), one module per helper as its package adds them:
//! `eaveProf`, `lipProf`, `railProf`, `band`, `bracket`, `hbar`, `vbar`, `vline`, `frameBars`, `diagBars`, `gridBars`,
//! `ajaCell`, `louvres`, `loggia`, `glassSlices`, `collarGlass` (line 420), `collar` (line 444), `collarStop` (line 474),
//! `seal` and `plantTerrace` (wave 1, package F3). `collar` reads the tower's collar bay from [`super::site`].

use super::Tower;
use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `collar(T, poly, key, rec)`: the stone base collar with its piers, X accents, oak band and giwa eave, stopping at the
/// stadium on the drum-side face (`collarStop`) with its glass set back in the junction bay (`collarGlass`).
pub fn collar(_tower: &mut Tower) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::Collar))
}
