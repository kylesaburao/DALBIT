//! `site.ring_furniture.main` (layer 4, package S6): the ring of trees in grates round `tree_r` in the free arcs
//! between the exits, columns and entry band, with lamps, benches and bins between (`ring_furniture`, `blocked`,
//! `free_arcs`, `put`); a piece within its reach of an owner's keep-out isn't placed.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, RING_FURNITURE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.ring_furniture.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(RING_FURNITURE, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(RING_FURNITURE)
}

/// `seoul.site.ring_furniture.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, RING_FURNITURE, key, inputs, build)
}
