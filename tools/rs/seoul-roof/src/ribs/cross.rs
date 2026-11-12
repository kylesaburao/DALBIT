//! The diamond cross pieces (package P14): `roof.cross.l<k>` (rows `house.roof.rib.<k>.2.<idx:03d>`, keep-outs
//! `lattice`).

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{CROSS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::ribs::RibKey;
use crate::ribs::nodes::nodes_id;
use crate::ribs::parts::rib_id;

/// A lobe's cross node's reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CrossSpec {
    /// The lobe.
    pub lobe: u32,
    /// The lobe's ribs, in key order.
    pub ribs: Vec<RibKey>,
    /// The lobe's node groups (their FIRST rib indices).
    pub nodes: Vec<u32>,
    /// The keep-out tiles its region touches.
    pub tiles: Vec<NodeId>,
}

/// The cross pieces' rows and `lattice` keep-outs.
pub fn build_cross(_inputs: &BuildInputs, _spec: &CrossSpec) -> BuildResult<()> {
    unported(CROSS)
}

/// `roof.cross.l<k>`: the lobe's ribs, its node groups, then the tiles.
pub fn cross_node(ctx: &NodeCtx, spec: &CrossSpec) -> Result<Node, RoofError> {
    let ribs = spec.ribs.iter().map(|&r| rib_id(r)).collect::<Result<Vec<_>, _>>()?;
    let nodes = spec
        .nodes
        .iter()
        .map(|&f| nodes_id(spec.lobe, f))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .nodes(&ribs)?
        .nodes(&nodes)?
        .nodes(&spec.tiles)?;
    let spec = spec.clone();
    element_node(ctx, CROSS, &ids::lobe_key(spec.lobe), inputs, move |i| {
        build_cross(i, &spec)
    })
}
