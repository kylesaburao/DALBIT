//! `site.forecourt.<n>` (layer 3, package S5): a boulevard walk's strip paved on from where the district's walk stops
//! to the entry plaza (`forecourt`); none when the walk runs to the paving's end.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{FORECOURT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.forecourt.<key>` (`key` `names::ids::forecourt_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FORECOURT, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(FORECOURT)
}

/// `seoul.site.forecourt.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, FORECOURT, key, inputs, build)
}
