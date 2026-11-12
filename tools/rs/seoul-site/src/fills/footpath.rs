//! `site.footpath.<path>` (layer 3, package S5): a footpath group (`footpaths`): the south primary (`axis_x`), the
//! north promenade and its links (`north`), each boulevard link with its leg and tower link (`link_line`'s rule,
//! `tower_link`), and the yard's link to the east tower's walk (`yard_link`, which sets `yard_link_x`). A link that
//! can't fit is a recorded give-up.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{FOOTPATH, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.footpath.<key>` (`key` one of `names::ids::FOOTPATHS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FOOTPATH, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(FOOTPATH)
}

/// `seoul.site.footpath.<key>`: the primaries (`fills::primaries`), `extra` (the walks, for `yard`), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, FOOTPATH, key, inputs, build)
}
