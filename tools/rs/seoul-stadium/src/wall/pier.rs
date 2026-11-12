//! `stadium.wall_pier.<n:03>` (layer 2, package ST7): an outer pier with its shoe, bolts, band and base
//! (`seoul_stadium_wall_piers`), reserving `wall-pier`; its facts are the BAND strips wrapped round it. ST7's kernel
//! here: `pier(&Pier, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::Strips;

use crate::error::StadiumError;
use crate::forks::bearings;
use crate::names::ids;
use crate::names::kinds::{Layer, WALL_PIER};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::{grid, spans};

/// `stadium.wall_pier.<n:03>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(WALL_PIER, &ids::serial_key(n))
}

/// The build: the BAND strips round it.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Strips> {
    unported(WALL_PIER)
}

/// `stadium.wall_pier.<n:03>`: the pier table, the spans, the fork bearings, Production's rig envelopes, then
/// `consts`.
pub fn node(ctx: &NodeCtx, n: u32, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&grid::id()?)?
        .node(&spans::id()?)?
        .node(&bearings::id()?)?
        .node(&ids::rig_envelopes()?)?
        .sources(consts);
    element_node(ctx, WALL_PIER, &ids::serial_key(n), inputs, build)
}
