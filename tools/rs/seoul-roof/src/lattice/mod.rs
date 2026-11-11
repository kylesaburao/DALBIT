//! The lattice's lines (layer 3, package P12): per lobe its bounds, focus, the two families' pencils, the courses and
//! the crossings.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::{LINES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::shell_id;

/// `roof.lines.l<k>`.
pub fn lines_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(LINES, &ids::lobe_key(k))
}

/// A lobe's lines (P12's `LobeLines`).
pub fn build_lines(_inputs: &BuildInputs, _lobe: u32) -> BuildResult<()> {
    unported(LINES)
}

/// `roof.lines.l<k>`: the shell, then `consts` (the Kit fields it reads).
pub fn lines_node(ctx: &NodeCtx, k: u32, consts: &[SourceId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill).node(&shell_id()?)?.sources(consts);
    element_node(ctx, LINES, &ids::lobe_key(k), inputs, move |i| build_lines(i, k))
}
