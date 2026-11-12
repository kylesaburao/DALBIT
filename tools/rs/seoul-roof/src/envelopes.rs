//! `roof.envelopes.main` (the envelopes layer, package P11): the Roof's boxes Towers' checks read, clear of the shoes.

use graph::{BuildInputs, Node};
use seoul_core::facts::RoofEnvelope;

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{ENVELOPES, Layer, SLOT, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use seoul_core::facts::tower_key::TowerKey;

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<RoofEnvelope>> {
    unported(ENVELOPES)
}

/// `roof.envelopes.main`: the shell, the spine curves and the slots in seat order, then the shoes.
pub fn node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let per = |kind| {
        towers
            .iter()
            .map(|&t| tower_kind_id(kind, t))
            .collect::<Result<Vec<_>, _>>()
    };
    let inputs = Inputs::new(Layer::Envelopes)
        .node(&shell_id()?)?
        .nodes(&per(SPINE_CURVE)?)?
        .nodes(&per(SLOT)?)?
        .node(&ids::shoes()?)?;
    element_node(ctx, ENVELOPES, MAIN, inputs, build)
}
