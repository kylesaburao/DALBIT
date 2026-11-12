//! `site.plate.main` (layer 2): the plate's cuts (the held District block's PlateCuts and Below's openings), reserved
//! as
//! `plate-cut` cover regions from the plate's underside (`road_z - ground_t`) to its top: the Site's closing courses
//! lie over them, and `site.cut_closed_below` asserts it.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::kinds::{Layer, PLATE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.plate.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(PLATE)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<crate::facts::PlanRect>> {
    unported(PLATE)
}

/// `seoul.site.plate.main`: the district, the District block, Below's openings.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::district::id()?)?
        .node(&crate::inputs::district_block::id()?)?
        .node(&crate::inputs::openings::id()?)?;
    element_node(ctx, PLATE, ids::MAIN, inputs, build)
}
