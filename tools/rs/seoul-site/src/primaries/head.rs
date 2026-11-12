//! `site.head.<head>` (layer 2): a service head's box over one of Below's stairs (`Site.heads`: walls on the sides no
//! owner closes, cut clear of the footprints and columns by `JOINT`), reserving `head` grown by `JOINT`. A head whose
//! opening lies inside another owner is a recorded give-up (`lost_heads`), not built.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::facts::Head;
use crate::names::ids::{self, OpeningName};
use crate::names::kinds::{HEAD, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.head.<head>`.
pub fn id(h: OpeningName) -> Result<NodeId, SiteError> {
    ids::site(HEAD, h.key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Option<Head>> {
    unported(HEAD)
}

/// `seoul.site.head.<head>`: its opening, the footprints, the columns.
pub fn node(ctx: &NodeCtx, h: OpeningName, footprints: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&super::opening::id(h)?)?
        .nodes(footprints)?
        .node(&super::columns::id()?)?;
    element_node(ctx, HEAD, h.key, inputs, build)
}
