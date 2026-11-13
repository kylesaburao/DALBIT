//! The court's ceiling: the trimmers, beams, stubs, rafters and cove under the roof slab over the court, and its hidden
//! lights (b7's design, `docs/detail-notes/66/facade-detail.md` section 4), placed against the building's plate
//! ([`super::Ctx::plate`]) and into each strip's ceiling element (b7's `junction.ceiling.<strip>`). It makes no part
//! yet: its classes come with the user's acceptance of b7's design.

use super::{Ctx, JunctionPart};
use crate::Result;

/// The class's parts before their set-back. It makes none yet.
pub fn parts(_ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    Ok(Vec::new())
}
