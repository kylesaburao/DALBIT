//! The node groups (package P14): `roof.nodes.l<k>.<first idx>`, the nodes on one FIRST rib (rows
//! `house.roof.node.<k>.<NNNN>`, keep-outs `node`).

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{Layer, NODES};
use crate::names::rows::family::{FIRST, SECOND};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::ribs::RibKey;
use crate::ribs::frames::{crossings_id, ribframes_id};

/// A node group's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct NodesSpec {
    /// The lobe.
    pub lobe: u32,
    /// The FIRST rib's index.
    pub first: u32,
    /// The SECOND ribs ending on it.
    pub second: Vec<u32>,
    /// The keep-out tiles its region touches.
    pub tiles: Vec<NodeId>,
}

/// `roof.nodes.l<k>.<first idx>`.
pub fn nodes_id(lobe: u32, first: u32) -> Result<NodeId, RoofError> {
    ids::roof(NODES, &ids::nodes_key(lobe, first))
}

/// A node group's rows and `node` keep-outs (facts: P14's `FinCut`).
pub fn build_nodes(_inputs: &BuildInputs, _spec: &NodesSpec) -> BuildResult<()> {
    unported(NODES)
}

/// `roof.nodes.<key>`: the lobe's crossings, the FIRST frame, the SECOND frames ending there, then the tiles.
pub fn nodes_node(ctx: &NodeCtx, spec: &NodesSpec) -> Result<Node, RoofError> {
    let rib = |family, index| {
        ribframes_id(RibKey {
            lobe: spec.lobe,
            family,
            index,
        })
    };
    let second = spec
        .second
        .iter()
        .map(|&i| rib(SECOND, i))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&crossings_id(spec.lobe)?)?
        .node(&rib(FIRST, spec.first)?)?
        .nodes(&second)?
        .nodes(&spec.tiles)?;
    let spec = spec.clone();
    element_node(ctx, NODES, &ids::nodes_key(spec.lobe, spec.first), inputs, move |i| {
        build_nodes(i, &spec)
    })
}
