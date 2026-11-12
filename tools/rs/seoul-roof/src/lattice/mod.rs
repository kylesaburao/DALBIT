//! The lattice's lines (layer 3, package P12; `seoul_roof_lattice.py`): per lobe its bounds, the towers' foci, the
//! two rib families' pencils, their crossings and the course step ([`lines`]), node `roof.lines.l<k>`; and the
//! crossings a node stands at, given the ribs' runs ([`crossings`]), which node `roof.crossings.l<k>` keeps.

pub mod crossings;
pub mod lines;

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::shell::ShellData;
use seoul_core::{ElementId, ElementRows};

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::lattice::lines::{LobeLines, lobe_lines};
use crate::names::ids;
use crate::names::kinds::{LINES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::shell_id;

/// `roof.lines.l<k>`.
pub fn lines_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(LINES, &ids::lobe_key(k))
}

/// Lobe k's lines from the shell's data: no rows and no keep-outs.
pub fn build_lines(inputs: &BuildInputs, lobe: u32) -> BuildResult<LobeLines> {
    let shell: ElementOut<ShellData> = inputs.get(&ids::link(Layer::Fill, &shell_id()?)?)?;
    let id = lines_id(lobe)?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(id.as_str()).map_err(RoofError::from)?),
        keep_outs: Vec::new(),
        facts: lobe_lines(&shell.facts, lobe as usize)?,
        layout: (),
    })
}

/// `roof.lines.l<k>`: the shell, whose parameters carry every value the lines read but the roof dims (code).
pub fn lines_node(ctx: &NodeCtx, k: u32) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Fill).node(&shell_id()?)?;
    element_node(ctx, LINES, &ids::lobe_key(k), inputs, move |i| build_lines(i, k))
}
