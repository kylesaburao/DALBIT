//! `stadium.omitted.main` (layer 1, package ST2): the omitted archive objects (`seoul_stadium.omitted`), the page's
//! `omitted` table and the drum plan's omitted ids.

use graph::{BuildInputs, Node, NodeId, SourceId};
use serde::{Deserialize, Serialize};

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{Layer, OMITTED};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::grid;

/// One omitted archive object (`OMITTED_ID`, `OMITTED_REASON`, `seoul_stadium.py:128`).
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Omitted {
    /// `id`: its archive id.
    pub id: String,
    /// `reason`: the answer that drops it.
    pub reason: String,
}

/// `stadium.omitted.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(OMITTED)
}

/// The build: the omitted objects in the Python's order.
pub fn build(_inputs: &BuildInputs) -> BuildResult<Vec<Omitted>> {
    unported(OMITTED)
}

/// `stadium.omitted.main`: the pier table (the columns its grade piers replace), then `consts` (the archive's
/// columns and fascias).
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Interface).node(&grid::id()?)?.sources(consts);
    element_node(ctx, OMITTED, MAIN, inputs, build)
}
