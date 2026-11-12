//! `site.groves.main` (layer 4, package S6): the groves: seeded centres and jittered trees on the lawn, each candidate
//! tested against the keep-out registry (`paved`, `lawn`, the owners), never against placed rows (`groves`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{GROVES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.groves.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(GROVES, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(GROVES)
}

/// `seoul.site.groves.<key>`: the primaries (`fills::primaries`), `extra` (the `paved` and `lawn` tiles), then
/// `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, GROVES, key, inputs, build)
}
