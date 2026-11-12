//! `site.columns.main` (layer 2): the portal columns' outlines (`Site.columns`), reserving `column` grown by `JOINT`.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::kinds::{COLUMNS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.columns.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(COLUMNS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<Vec<geom::Vec2>>> {
    unported(COLUMNS)
}

/// `seoul.site.columns.main`: the archive's outlines.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary).node(&crate::inputs::archive::id()?)?;
    element_node(ctx, COLUMNS, ids::MAIN, inputs, build)
}
