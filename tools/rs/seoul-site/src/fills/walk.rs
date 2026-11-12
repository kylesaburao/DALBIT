//! `site.walk.<T>` (layer 3, package S5): the 12-wide walk round a tower's free faces off the plaza, with its corners
//! and pads (`walks`, `walk_pad`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, WALK};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.walk.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(WALK, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(WALK)
}

/// `seoul.site.walk.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, WALK, key, inputs, build)
}
