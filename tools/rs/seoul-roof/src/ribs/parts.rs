//! The rib parts (package P14): `roof.rib.l<k>.f<fam>.<idx:03>` (rows `house.roof.rib.<k>.<fam>.<idx:03d>`, keep-outs
//! `lattice`), placed in decision 8's reservation order.

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{Layer, RIB};
use crate::names::rows::family::FIRST;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::ribs::RibKey;
use crate::ribs::frames::ribframes_id;

/// A rib node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RibSpec {
    /// The rib.
    pub rib: RibKey,
    /// The keep-out tiles its region touches (`structure`, `hub`, `fin`, `node`).
    pub tiles: Vec<NodeId>,
    /// Lower-index ribs of its family it touches.
    pub touching: Vec<u32>,
    /// For a SECOND rib, the FIRST ribs it lands on.
    pub landed: Vec<u32>,
}

/// `roof.rib.<key>`.
pub fn rib_id(rib: RibKey) -> Result<NodeId, RoofError> {
    ids::roof(RIB, &ids::rib_key(rib.lobe, rib.family, rib.index))
}

/// A rib's rows and `lattice` keep-outs (facts: its tops, over-S envelope and `FinCut`).
pub fn build_rib(_inputs: &BuildInputs, _spec: &RibSpec) -> BuildResult<()> {
    unported(RIB)
}

/// `roof.rib.<key>`: its frames, the tiles, the lower-index ribs of its family it touches, then the FIRST ribs it
/// lands on.
pub fn rib_node(ctx: &NodeCtx, spec: &RibSpec) -> Result<Node, RoofError> {
    let touching = spec
        .touching
        .iter()
        .map(|&index| rib_id(RibKey { index, ..spec.rib }))
        .collect::<Result<Vec<_>, _>>()?;
    let landed = spec
        .landed
        .iter()
        .map(|&index| {
            rib_id(RibKey {
                family: FIRST,
                index,
                ..spec.rib
            })
        })
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&ribframes_id(spec.rib)?)?
        .nodes(&spec.tiles)?
        .nodes(&touching)?
        .nodes(&landed)?;
    let key = ids::rib_key(spec.rib.lobe, spec.rib.family, spec.rib.index);
    let spec = spec.clone();
    element_node(ctx, RIB, &key, inputs, move |i| build_rib(i, &spec))
}
