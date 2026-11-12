//! `roof.curb.<T>` (layer 3, package P17): the curb on a tower's fin faces (rows `house.roof.fin_curb.<key>.<fin>`,
//! model `Curb`), its widths from `names::curb`.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{CURB, FIN, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use seoul_core::facts::tower_key::TowerKey;

/// A curb's rows.
pub fn build(_inputs: &BuildInputs, _tower: TowerKey) -> BuildResult<()> {
    unported(CURB)
}

/// `roof.curb.<T>`: the tower's fin faces, the fills near that tower (their `FinCut`), the shell, then `consts`.
pub fn node(ctx: &NodeCtx, t: TowerKey, fills: &[NodeId], consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill)
        .node(&tower_kind_id(FIN, t)?)?
        .nodes(fills)?
        .node(&shell_id()?)?
        .sources(consts);
    element_node(ctx, CURB, ids::tower_key(t), inputs, move |i| build(i, t))
}
