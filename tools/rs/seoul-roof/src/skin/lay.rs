//! `roof.skin_low.l<k>.b<bay>` and `roof.skin_high.l<k>.b<bay>`: the low and high plates of one bay (rows
//! `house.roof.skin_course.<NNNN>`, keep-outs `skin-inner`); a high bay reads the low plates of its own and its
//! neighbour bays.

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{Layer, SKIN_HIGH, SKIN_LOW};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::shell_id;
use crate::skin::domain::domain_id;

/// A skin bay node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BaySpec {
    /// The lobe.
    pub lobe: u32,
    /// The bay.
    pub bay: u32,
    /// The keep-out tiles its region touches (`structure`, `lattice`, `fin`).
    pub tiles: Vec<NodeId>,
    /// For a high bay, the low bays it reads (its own and its neighbours).
    pub low: Vec<u32>,
}

/// `roof.skin_low.<key>`.
pub fn low_id(lobe: u32, bay: u32) -> Result<NodeId, RoofError> {
    ids::roof(SKIN_LOW, &ids::bay_key(lobe, bay))
}

/// A low bay's rows and `skin-inner` keep-outs (facts: joints, cells, `FinCut`).
pub fn build_low(_inputs: &BuildInputs, _spec: &BaySpec) -> BuildResult<()> {
    unported(SKIN_LOW)
}

/// A high bay's rows and `skin-inner` keep-outs.
pub fn build_high(_inputs: &BuildInputs, _spec: &BaySpec) -> BuildResult<()> {
    unported(SKIN_HIGH)
}

/// `roof.skin_low.<key>`: the lobe's domain, the shell, then the tiles.
pub fn low_node(ctx: &NodeCtx, spec: &BaySpec) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&domain_id(spec.lobe)?)?
        .node(&shell_id()?)?
        .nodes(&spec.tiles)?;
    let spec = spec.clone();
    element_node(ctx, SKIN_LOW, &ids::bay_key(spec.lobe, spec.bay), inputs, move |i| {
        build_low(i, &spec)
    })
}

/// `roof.skin_high.<key>`: the lobe's domain, the shell, the tiles, then the low bays it reads.
pub fn high_node(ctx: &NodeCtx, spec: &BaySpec) -> Result<Node, RoofError> {
    let low = spec
        .low
        .iter()
        .map(|&b| low_id(spec.lobe, b))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&domain_id(spec.lobe)?)?
        .node(&shell_id()?)?
        .nodes(&spec.tiles)?
        .nodes(&low)?;
    let spec = spec.clone();
    element_node(ctx, SKIN_HIGH, &ids::bay_key(spec.lobe, spec.bay), inputs, move |i| {
        build_high(i, &spec)
    })
}
