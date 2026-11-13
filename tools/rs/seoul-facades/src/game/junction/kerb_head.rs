//! The junction's kerb and head: the stone kerb on the slab with its joints and corner returns, the drums at J's
//! corners and the steel head under the roof (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), each its
//! table row ([`super::table_parts`]) in its face's bay element (`junction.bay.<face>`).

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::KerbHead)
}
