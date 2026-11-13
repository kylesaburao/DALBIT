//! The junction's posts: the shoes, oak inner posts and caps on the mullions, the corner posts with their collars and
//! caps, and the roof posts' shoes and caps (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), each its
//! table row ([`super::table_parts`]) in its face's bay or posts element (`junction.bay.<face>`,
//! `junction.posts.<face>`).

use super::{Ctx, JunctionPart, Package, table_parts};
use crate::Result;

/// The package's parts before their set-back: its classes' built rows, in the table's order.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    table_parts(ctx, Package::Posts)
}
