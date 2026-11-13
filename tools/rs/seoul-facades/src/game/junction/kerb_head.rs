//! The junction's kerb and head: the stone kerb on the slab, the drums at J's corners and the bronze head under the
//! roof (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), placed against the building's plate
//! ([`super::Ctx::plate`]) and into each face's bay element (b7's `junction.bay.<face>`). It makes no part yet: its
//! rows come from the table (`super::table`) in the next package.

use super::{Ctx, JunctionPart};
use crate::Result;

/// The class's parts before their set-back. It makes none yet.
pub fn parts(_ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    Ok(Vec::new())
}
