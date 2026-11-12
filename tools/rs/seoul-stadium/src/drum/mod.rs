//! The drum (layer 4, package ST3; `seoul_stadium_drum` and `seoul_stadium_wall_base`): `stadium.drum_bay.k<k:03>`
//! (here: a facet's foot band and concourse roof), the end screens ([`screen`]), the two columns ([`column`]) and the
//! fluted base ([`base`]); the pieces' kernels are [`foot`], [`roof`] and [`elevation`]. ST3's kernel here:
//! `drum_bay(k, &DrumPlan) -> ElementOut<DrumFacts>`.

pub mod base;
pub mod column;
pub mod elevation;
pub mod foot;
pub mod roof;
pub mod screen;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{DRUM_BAY, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::drum_plan;

/// A bay's facts (its soffit lights and records; ST3 names its fields).
pub type DrumFacts = ();

/// `stadium.drum_bay.k<k:03>`.
pub fn id(k: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(DRUM_BAY, &ids::facet_key(k))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<DrumFacts> {
    unported(DRUM_BAY)
}

/// `stadium.drum_bay.k<k:03>`: the drum plan, the keep-out tiles it clears, then `consts`.
pub fn node(ctx: &NodeCtx, k: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&drum_plan::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, DRUM_BAY, &ids::facet_key(k), inputs, build)
}
