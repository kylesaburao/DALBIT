//! `site.columns.main` (layer 2): the portal columns' outlines (`Site.columns`, CCW), reserving `column` (each
//! outline's convex parts) grown by `JOINT` over the plate's band. Inputs: the archive's facts, the district's.

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;
use poly::convex::is_convex_any;
use poly::triangulate::convex_parts;

use crate::error::SiteError;
use crate::facts::{ArchiveFacts, District};
use crate::names::ids;
use crate::names::keepout::COLUMN;
use crate::names::kinds::{COLUMNS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::footprint::outline_error;
use crate::primaries::view::fact;
use crate::primaries::view::keep::{element, joint_clearance, prism_keep_outs};

/// `seoul.site.columns.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(COLUMNS)
}

/// The columns' keep-outs: each outline (or its convex parts, when it isn't convex) grown by `JOINT`.
pub fn keep_outs(owner: &NodeId, columns: &[Vec<Vec2>], d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let mut parts = Vec::new();
    for c in columns {
        if is_convex_any(c) {
            parts.push(c.clone());
        } else {
            parts.extend(convex_parts(c).map_err(outline_error)?);
        }
    }
    prism_keep_outs(owner, COLUMN, &parts, d, &joint_clearance(d)?)
}

/// The build: the archive's outlines and their keep-outs.
pub fn build(inputs: &BuildInputs) -> BuildResult<Vec<Vec<Vec2>>> {
    let a: ArchiveFacts = fact(inputs, Layer::Primary, &crate::inputs::archive::id()?)?;
    let d: District = fact(inputs, Layer::Primary, &crate::inputs::district::id()?)?;
    let keep = keep_outs(&id()?, &a.columns, &d)?;
    Ok(element(COLUMNS, ids::MAIN, keep, a.columns)?)
}

/// `seoul.site.columns.main`: the archive's facts, the district's.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::archive::id()?)?
        .node(&crate::inputs::district::id()?)?;
    element_node(ctx, COLUMNS, ids::MAIN, inputs, build)
}
