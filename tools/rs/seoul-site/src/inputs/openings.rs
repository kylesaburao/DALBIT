//! `site.openings.main` (layer 1, package S1): Below's PlateOpenings, read from the committed Below pages through
//! seoul-core's page reader,
//! each keyed by `names::ids::OPENINGS` and given its door face (Below's, else `consts::site::OPENING_DOORS`').

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::PlateOpening;
use crate::names::ids;
use crate::names::kinds::{Layer, OPENINGS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.openings.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(OPENINGS)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<PlateOpening>> {
    unported(OPENINGS)
}

/// `seoul.site.openings.main`: the Below pages (`page.Below`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        OPENINGS,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}
