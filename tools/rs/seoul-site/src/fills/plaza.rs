//! `site.plaza.<course>` (layer 3, package S4): the ring plaza's courses (`plaza`, `plaza_bed`, `foot_course`,
//! `collars`): polar slabs and bands, the kerb ring, the joint bed, the drum's foot course with its brass line, the
//! columns' collars; each course cut against the foundations' convex parts (`tower_cut`) and the openings (`clip_fit`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, PLAZA};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.plaza.<key>` (`key` one of `names::ids::PLAZA_COURSES`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PLAZA, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(PLAZA)
}

/// `seoul.site.plaza.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, PLAZA, key, inputs, build)
}
