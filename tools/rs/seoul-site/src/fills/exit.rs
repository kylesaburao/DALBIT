//! `site.exit.<nnn>` (layer 3, package S5): one exit's paving from its threshold across the plaza (up to a tower's
//! face where its route lands on one), its threshold slab, lines and bollards (`exits`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{EXIT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.exit.<key>` (`key` `names::ids::exit_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(EXIT, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(EXIT)
}

/// `seoul.site.exit.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, EXIT, key, inputs, build)
}
