//! `site.district_block.main` (layer 1, package S1): the District block (Boulevard, ServiceRoad, Yard, PlateCuts),
//! read from the committed Site
//! page and held: DistrictPlan is built from it and stays as it is (the director's answer (a)).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::DistrictBlock;
use crate::names::ids;
use crate::names::kinds::{DISTRICT_BLOCK, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.district_block.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DISTRICT_BLOCK)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<DistrictBlock> {
    unported(DISTRICT_BLOCK)
}

/// `seoul.site.district_block.main`: the committed Site pages (`page.Site`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        DISTRICT_BLOCK,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}
