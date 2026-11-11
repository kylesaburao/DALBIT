//! `roof.skin_cap.<T>` and `roof.skin_crown.main`: the spine caps (rows `house.roof.spine_cap.<i+1:03d>`) and the crown
//! cap (`house.roof.crown_cap.001`), each reserving `skin-inner`.

use graph::{BuildInputs, Node};

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{Layer, SKIN_CAP, SKIN_CROWN, SLOT};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use crate::spines::crown_id;
use seoul_core::facts::tower_key::TowerKey;

/// A spine cap's rows and `skin-inner` keep-outs.
pub fn build_cap(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(SKIN_CAP)
}

/// The crown cap's rows and `skin-inner` keep-outs.
pub fn build_crown(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(SKIN_CROWN)
}

/// `roof.skin_cap.<T>`: the shell, the crown, then the tower's slot.
pub fn cap_node(ctx: &NodeCtx, t: TowerKey) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .node(&tower_kind_id(SLOT, t)?)?;
    element_node(ctx, SKIN_CAP, ids::tower_key(t), inputs, move |i| build_cap(i, t))
}

/// `roof.skin_crown.main`: the shell, the crown, then the slots in seat order.
pub fn crown_node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let slots = towers
        .iter()
        .map(|&t| tower_kind_id(SLOT, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .nodes(&slots)?;
    element_node(ctx, SKIN_CROWN, MAIN, inputs, build_crown)
}
