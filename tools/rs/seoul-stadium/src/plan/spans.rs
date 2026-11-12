//! `stadium.spans.main` (layer 1, package ST2): the openings' spans in the glazing line and the arch over the arrival
//! (`seoul_stadium_drum.opening_spans`, `Arch`), reserving `opening-span`. ST2's kernel here: `spans(..) ->
//! Vec<Span>`.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::{Arch, Span};

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{JOINTS, Layer, SPANS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.spans.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(SPANS)
}

/// The build: the spans in archive-degree order and the arch.
pub fn build(_inputs: &BuildInputs) -> BuildResult<(Vec<Span>, Arch)> {
    unported(SPANS)
}

/// `stadium.spans.main`: the joints, then `consts` (the dims' Kit fields and archive objects).
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface).node(&ids::all(JOINTS)?)?.sources(consts);
    element_node(ctx, SPANS, MAIN, inputs, build)
}
