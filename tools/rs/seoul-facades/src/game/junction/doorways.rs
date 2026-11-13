//! The court's doorways (the court's phase): one on each chamfer face, in the portal design accepted for SKY GATE's
//! terrace stops (b7's design, `docs/detail-notes/66/facade-detail.md` section 9; the NE doorway's short side, option
//! (c)), each its table row ([`super::table_parts`]) in its chamfer's door element (`junction.door.<face>`). The bay
//! rows a doorway replaces are not built ([`super::table::JunctionTable::built_for`]).

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::Doorways)
}
