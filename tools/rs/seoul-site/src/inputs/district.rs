//! `site.district.main` (layer 1, package S1): DistrictPlan's values the Site reads (`DistrictPlan.luau`'s GROUND.D,
//! GROUND.plates, GROUND.street,
//! PLACES.D, STREETS and the BVX_S and BVX_N BLOCKS, read with luaupage), with `SETBACK` from `consts::district`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::District;
use crate::names::ids;
use crate::names::kinds::{DISTRICT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.district.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DISTRICT)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<District> {
    unported(DISTRICT)
}

/// `seoul.site.district.main`: the DistrictPlan page (`page.DistrictPlan`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        DISTRICT,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}
