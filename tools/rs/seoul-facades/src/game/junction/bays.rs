//! The junction's bays: the panes in each bay of J's faces and their frame (sub-mullions, the three transoms, beads and
//! corner closers) (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), each its table row
//! ([`super::table_parts`]) in its face's bay element (`junction.bay.<face>`).

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::Bays)
}
