//! `site.drum.main` (layer 2): the drum's disc about the root (`Site.drum`, scene.json's `stadium_outer_radius`),
//! reserving
//! `drum` grown by `JOINT`.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::kinds::{DRUM, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.drum.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DRUM)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(DRUM)
}

/// `seoul.site.drum.main`: the archive's outlines.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary).node(&crate::inputs::archive::id()?)?;
    element_node(ctx, DRUM, ids::MAIN, inputs, build)
}
