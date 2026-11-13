//! The court's doorways (the court's phase): one on each chamfer face, in the portal design accepted for SKY GATE's
//! terrace stops (b7's design, `docs/detail-notes/66/facade-detail.md` section 9), placed against the building's plate
//! ([`super::Ctx::plate`]) and into each chamfer's door element (b7's `junction.door.<face>`). It makes no part yet:
//! its rows come from the table (`super::table`) in the next package.

use super::{Ctx, JunctionPart};
use crate::Result;

/// The class's parts before their set-back. It makes none yet.
pub fn parts(_ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    Ok(Vec::new())
}
