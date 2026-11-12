//! `production.ring_lines.<ring id>` (layer 4, package PR5): a ring's Tower white underside lines, broken round every
//! `ring-mount` keep-out it meets (`underside_rows`, `free_runs`, `seoul_production_rig.py`), chunked under
//! `RingLines`.

use graph::{BuildInputs, Node, NodeId};

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{Layer, RING_LINES};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::rings::ring_id;

/// A ring's lines' place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RingLinesSpec {
    /// The ring's id.
    pub ring: String,
    /// The keep-out tiles holding the `ring-mount` keep-outs under it.
    pub tiles: Vec<NodeId>,
}

/// `production.ring_lines.<ring id>`.
pub fn ring_lines_id(ring: &str) -> Result<NodeId, ProductionError> {
    ids::production(RING_LINES, ring)
}

/// A ring's lines.
pub fn build_ring_lines(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(RING_LINES)
}

/// `production.ring_lines.<ring id>`: the ring, then the tiles.
pub fn ring_lines_node(ctx: &NodeCtx, spec: &RingLinesSpec) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&ring_id(&spec.ring)?)?
        .nodes(&spec.tiles)?;
    element_node(ctx, RING_LINES, &spec.ring, inputs, build_ring_lines)
}
