//! `site.frames.main` (layer 3, package S6): the dark-stone kerbs round the ramp's trench, Below's openings and the
//! heads, in kerb lengths cut clear where an owner crosses, and the ramp's guard rail (`frames`, `kerb_lengths`,
//! `rail`).

pub mod kerb;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{FRAMES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.frames.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FRAMES, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(FRAMES)
}

/// `seoul.site.frames.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, FRAMES, key, inputs, build)
}
