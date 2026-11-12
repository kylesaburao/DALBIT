//! `site.path_lamps.main` (layer 4, package S6): lamps every `lamp_step` just off the grounds' flush paths and walks,
//! none on paving or near an owner (`path_lamps`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, PATH_LAMPS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.path_lamps.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PATH_LAMPS, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(PATH_LAMPS)
}

/// `seoul.site.path_lamps.<key>`: the primaries (`fills::primaries`), `extra` (the fills that lay paths, and the
/// `paved` tiles), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, PATH_LAMPS, key, inputs, build)
}
