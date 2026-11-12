//! `site.frame.main` (layer 2): the Site's frame (`seoul_landscape_base.Site`): the bounds and the ground's run east
//! (the
//! `g_plate_east` rule on the footprints), the roads (the last leg's band ended short of a head, `dead_end_bands`), the
//! boulevard's rects and the forecourt, the slot, the north promenade's line (`clear_line`'s exact line), the exits'
//! landings, and each head's eaves and door (`fit_head`'s candidate order); reserves `district` grown by `JOINT`.

pub mod doors;
pub mod east;
pub mod north;
pub mod roads;

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::kinds::{FRAME, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.frame.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(FRAME)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<crate::facts::SiteFrame> {
    unported(FRAME)
}

/// `seoul.site.frame.main`: the inputs, the footprints, the columns, the openings, then the heads.
pub fn node(ctx: &NodeCtx, footprints: &[NodeId], heads: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::district::id()?)?
        .node(&crate::inputs::district_block::id()?)?
        .node(&crate::inputs::archive::id()?)?
        .node(&crate::inputs::openings::id()?)?
        .nodes(footprints)?
        .node(&super::columns::id()?)?
        .nodes(heads)?;
    element_node(ctx, FRAME, ids::MAIN, inputs, build)
}
