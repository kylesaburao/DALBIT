//! [`ElementOut`]: every Roof node's output (design section 5), immutable and shared through the graph: its rows, the
//! keep-outs it reserves, the facts it exports to other nodes and sections, and the layout facts its own checks read.

use keepout::KeepOut;
use seoul_core::ElementRows;
use serde::{Deserialize, Serialize};

/// One node's output.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ElementOut<F, L = ()> {
    /// Its rows, element-local (empty for a node that places no part).
    pub rows: ElementRows,
    /// The keep-outs it reserves.
    pub keep_outs: Vec<KeepOut>,
    /// The facts it exports.
    pub facts: F,
    /// The layout facts its checks read (`()` when they read none beyond the rows).
    pub layout: L,
}
