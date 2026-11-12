//! `site.opening.<opening>` (layer 2): the truck ramp's trench or one of Below's shafts on the site (`Site.ramp`,
//! `Site.shafts`; an opening inside another owner's outline isn't the site's), reserving `opening` grown by `JOINT`.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::facts::PlateOpening;
use crate::names::ids::{self, OpeningName};
use crate::names::kinds::{Layer, OPENING};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.opening.<opening>`.
pub fn id(o: OpeningName) -> Result<NodeId, SiteError> {
    ids::site(OPENING, o.key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<PlateOpening> {
    unported(OPENING)
}

/// `seoul.site.opening.<opening>`: Below's openings, the archive's outlines, the footprints.
pub fn node(ctx: &NodeCtx, o: OpeningName, footprints: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::openings::id()?)?
        .node(&crate::inputs::archive::id()?)?
        .nodes(footprints)?;
    element_node(ctx, OPENING, o.key, inputs, build)
}
