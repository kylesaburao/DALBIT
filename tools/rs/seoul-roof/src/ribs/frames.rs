//! Rib frames and the kept crossings (package P13): `roof.ribframes.l<k>.f<fam>.<idx:03>` (runs, stations, frames, end
//! stops, extent and side-face planes; no rows) and `roof.crossings.l<k>` (the kept crossings with their NODE numbers).

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{CROSSINGS, Layer, RIBFRAMES, SPINE};
use crate::names::rows::family::FIRST;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::tower_kind_id;
use crate::ribs::RibKey;
use seoul_core::facts::tower_key::TowerKey;

/// A rib frame node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RibFrameSpec {
    /// The rib.
    pub rib: RibKey,
    /// The keep-out tiles its region touches (`structure`, `hub`, `fin`).
    pub tiles: Vec<NodeId>,
    /// For a SECOND rib, the lobe's FIRST rib indices whose frames it crosses.
    pub first: Vec<u32>,
}

/// `roof.ribframes.l<k>.f<fam>.<idx:03>`.
pub fn ribframes_id(rib: RibKey) -> Result<NodeId, RoofError> {
    ids::roof(RIBFRAMES, &ids::rib_key(rib.lobe, rib.family, rib.index))
}

/// `roof.crossings.l<k>`.
pub fn crossings_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(CROSSINGS, &ids::lobe_key(k))
}

/// A rib's frames (P13's `RibFrames`).
pub fn build_ribframes(_inputs: &BuildInputs, _spec: &RibFrameSpec) -> BuildResult<()> {
    unported(RIBFRAMES)
}

/// A lobe's kept crossings.
pub fn build_crossings(_inputs: &BuildInputs, _lobe: u32) -> BuildResult<()> {
    unported(CROSSINGS)
}

/// `roof.ribframes.<key>`: the lobe's lines, the tiles, the spines (their sections) in seat order, then the FIRST
/// frames a SECOND rib crosses.
pub fn ribframes_node(ctx: &NodeCtx, spec: &RibFrameSpec, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let spines = towers
        .iter()
        .map(|&t| tower_kind_id(SPINE, t))
        .collect::<Result<Vec<_>, _>>()?;
    let first = spec
        .first
        .iter()
        .map(|&index| {
            ribframes_id(RibKey {
                family: FIRST,
                index,
                ..spec.rib
            })
        })
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&lines_id(spec.rib.lobe)?)?
        .nodes(&spec.tiles)?
        .nodes(&spines)?
        .nodes(&first)?;
    let key = ids::rib_key(spec.rib.lobe, spec.rib.family, spec.rib.index);
    let spec = spec.clone();
    element_node(ctx, RIBFRAMES, &key, inputs, move |i| build_ribframes(i, &spec))
}

/// `roof.crossings.l<k>`: the lobe's rib frames, in key order.
pub fn crossings_node(ctx: &NodeCtx, k: u32, ribs: &[RibKey]) -> Result<Node, RoofError> {
    let frames = ribs.iter().map(|&r| ribframes_id(r)).collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill).nodes(&frames)?;
    element_node(ctx, CROSSINGS, &ids::lobe_key(k), inputs, move |i| {
        build_crossings(i, k)
    })
}
