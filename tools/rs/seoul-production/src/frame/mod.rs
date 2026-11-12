//! The frame's part rows (`seoul_production_rig.py`), one module per member family: the portal's footings, columns
//! and beams (package PR2), and the rings, hangers, cross members and PA steel (package PR3). This module holds the
//! portal member node, `production.portal.<archive id>` (layer 1, PR2): a footing's, column's (lowered to the portal
//! top, its cap by `Cap`) or kept beam's rows, chunked under `Frame` as `Footings`, `Columns` and `Beams`.

pub mod beam;
pub mod column;
pub mod cross;
pub mod footing;
pub mod hanger;
pub mod pa;
pub mod ring;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::ProductionError;
use crate::names::ids::{self, roof};
use crate::names::kinds::{Layer, PORTAL};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `production.portal.<archive id>`.
pub fn portal_id(member: &str) -> Result<NodeId, ProductionError> {
    ids::production(PORTAL, member)
}

/// A portal member's rows.
pub fn build_portal(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(PORTAL)
}

/// `production.portal.<archive id>`: the Roof's trusses and band (the portal top), then the source items its envelope
/// node reads (the frames' constants, its archive object and, a column's, its beams').
pub fn portal_node(ctx: &NodeCtx, member: &str, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&ids::roof_main(roof::TRUSSES)?)?
        .node(&ids::roof_main(roof::BAND)?)?
        .sources(sources);
    element_node(ctx, PORTAL, member, inputs, build_portal)
}
