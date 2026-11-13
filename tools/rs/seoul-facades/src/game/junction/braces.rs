//! The junction's braces' nodes: the gusset plates and pins where the X braces meet the slab, the roof and each other
//! (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), each its table row ([`super::table_parts`]) in its
//! main face's braces element (`junction.braces.<face>`).

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::Braces)
}
