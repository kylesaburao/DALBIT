//! The court's ceiling: the trimmers, beams, stubs, brackets, rafters, glow strips and the cove with its lip under the
//! roof slab over the court (b7's design, `docs/detail-notes/66/facade-detail.md` section 4), each its table row
//! ([`super::table_parts`]) in its strip's ceiling element (`junction.ceiling.<face>`), and the beams' hidden lights
//! ([`lights`]).

use std::collections::BTreeMap;

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;
use crate::game::GameLight;
use crate::names::ElementId;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::Ceiling)
}

/// The table's `kit:Soffit` lights on their beams, by element, each on its beam's row (its index among the earlier
/// `parts` of its element: `parts` is every part [`super::junction`] makes, in its rows' order). It makes none yet:
/// the lights are `ceiling_lights`'s, which this forwards to once it is in the package.
pub fn lights(_ctx: &Ctx<'_>, _parts: &[JunctionPart]) -> Result<BTreeMap<ElementId, Vec<GameLight>>> {
    Ok(BTreeMap::new())
}
