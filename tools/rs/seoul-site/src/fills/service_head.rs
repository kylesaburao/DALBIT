//! `site.service_head.<head>` (layer 3, package S6): a service head's pavilion over Below's stair: walls, the roof
//! with its eaves, the door leaf in its gate model, the lettered signs and its path to the yard's link
//! (`service_heads`, `head_top`, `walls_round`, `pavilion_over`, `clear_path`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, SERVICE_HEAD};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.service_head.<key>` (`key` a key of `names::ids::HEADS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(SERVICE_HEAD, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(SERVICE_HEAD)
}

/// `seoul.site.service_head.<key>`: the primaries (`fills::primaries`), `extra` (`site.footpath.yard`), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, SERVICE_HEAD, key, inputs, build)
}
