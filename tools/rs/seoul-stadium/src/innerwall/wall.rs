//! `stadium.innerwall.s<n>` (layer 4, package ST9; `seoul_stadium_innerwall`): a sector's inner glazing, mullions and
//! cuts between the standing piers. ST9's kernel here: `chord(k, ..)`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::entrances::specs;
use crate::error::StadiumError;
use crate::innerwall::piers;
use crate::names::ids;
use crate::names::kinds::{INNERWALL, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.innerwall.s<n>`.
pub fn id(n: u32) -> Result<NodeId, StadiumError> {
    ids::stadium(INNERWALL, &ids::sector_key(n))
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(INNERWALL)
}

/// `stadium.innerwall.s<n>`: the standing piers, the entrances' plan, the openings, the keep-out tiles it clears,
/// then `consts`.
pub fn node(ctx: &NodeCtx, n: u32, tiles: &[NodeId], consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&piers::set_id()?)?
        .node(&specs::id()?)?
        .node(&openings::id()?)?
        .nodes(tiles)?
        .sources(consts);
    element_node(ctx, INNERWALL, &ids::sector_key(n), inputs, build)
}
