//! `site.face_kerb.<T>` (layer 3, package S5): the dark-stone kerb along a tower's faces over the plaza, under which
//! every cut course ends (`face_kerbs`, `face_beds`, `bed_runs`, `kerb_pieces`).

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{FACE_KERB, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.face_kerb.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FACE_KERB, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(FACE_KERB)
}

/// `seoul.site.face_kerb.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    element_node(ctx, FACE_KERB, key, inputs, build)
}
