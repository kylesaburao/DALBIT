//! `site.approach.<opening>` (layer 3, package S6): the dark-stone landing before a door Below's head opens onto the
//! site, and its path (`approaches`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{APPROACH, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.approach.<key>` (`key` the key of an opening whose door opens onto the site).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(APPROACH, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(APPROACH)
}

/// `seoul.site.approach.<key>`: the primaries (`fills::primaries`), `extra` (`site.footpath.yard`), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, APPROACH, key, inputs, build)
}
