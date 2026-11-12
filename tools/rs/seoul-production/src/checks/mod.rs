//! Production's check nodes (layer 6, package PR7): a check on one element or on the whole section, each reading the
//! elements' outputs (section 7's C, L, W and P forms), one module per family: [`rig`], [`fixtures`], [`strips`],
//! [`compounds`] and [`section`].

pub mod compounds;
pub mod fixtures;
pub mod rig;
pub mod section;
pub mod strips;

use graph::{BuildInputs, Node, NodeId};

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{CHECK, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// A check's outcomes.
pub fn build_check(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(CHECK)
}

/// `production.check.<check>.<element>`: the element, then what else the check reads.
pub fn check_node(ctx: &NodeCtx, check: &str, element: &NodeId, reads: &[NodeId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Check).node(element)?.nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_key(check, element), inputs, build_check)
}

/// `production.check.<check>.main`: what the whole-section check reads.
pub fn check_main_node(ctx: &NodeCtx, check: &str, reads: &[NodeId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Check).nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_main_key(check), inputs, build_check)
}
