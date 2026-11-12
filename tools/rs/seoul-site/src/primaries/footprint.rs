//! `site.footprint.<T>` (layer 2): a tower's footprint and its convex parts, reserving `foundation` (the parts grown by
//! `JOINT`). One fact, two producers: Stage A (package S2) rebuilds the Python's (`seoul_towers.footprints`' kit
//! branch, `seoul_towers.py:296`: the hull of the raft's corners and the collar's outline, cut outside the drum's outer
//! line), Stage B (package S7) takes seoul-facades' footprint and applies the same cut. Every reader is unchanged.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;

use crate::error::SiteError;
use crate::facts::Footprint;
use crate::names::ids;
use crate::names::kinds::{FOOTPRINT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.footprint.<T>`.
pub fn id(t: TowerKey) -> Result<NodeId, SiteError> {
    ids::site(FOOTPRINT, ids::tower_key(t))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Footprint> {
    unported(FOOTPRINT)
}

/// `seoul.site.footprint.<T>`: the tower's placed form (`seoul.towers.form.<T>`), the archive's outlines, then
/// `consts` (the archive raft and the frames).
pub fn node(ctx: &NodeCtx, t: TowerKey, consts: &[SourceId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&ids::towers_form(t)?)?
        .node(&crate::inputs::archive::id()?)?
        .sources(consts);
    element_node(ctx, FOOTPRINT, ids::tower_key(t), inputs, build)
}
