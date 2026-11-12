//! The Roof's check nodes (layer 4, package P18): contacts between two elements, a check on one element or the whole
//! section, and the fork clearances. Each reads the elements' outputs as source items.

use graph::{BuildInputs, Node, NodeId};
use seoul_core::facts::ForkClearances;

use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{CHECK, CONTACTS, FORKS, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// The contacts between two elements.
pub fn build_contacts(_inputs: &BuildInputs, _n: u32) -> BuildResult<()> {
    unported(CONTACTS)
}

/// A check's outcomes.
pub fn build_check(_inputs: &BuildInputs, _check: &str) -> BuildResult<()> {
    unported(CHECK)
}

/// The fork clearances.
pub fn build_forks(_inputs: &BuildInputs) -> BuildResult<ForkClearances> {
    unported(FORKS)
}

/// `roof.contacts.<n>`: elements `a` and `b`.
pub fn contacts_node(ctx: &NodeCtx, n: u32, a: &NodeId, b: &NodeId) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Check).node(a)?.node(b)?;
    element_node(ctx, CONTACTS, &n.to_string(), inputs, move |i| build_contacts(i, n))
}

/// `roof.check.<check>.<element>`: the element, then what else the check reads.
pub fn check_node(ctx: &NodeCtx, check: &str, element: &NodeId, reads: &[NodeId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Check).node(element)?.nodes(reads)?;
    let key = ids::check_key(check, element);
    let check = check.to_owned();
    element_node(ctx, CHECK, &key, inputs, move |i| build_check(i, &check))
}

/// `roof.check.<check>.main`: what the whole-section check reads.
pub fn check_main_node(ctx: &NodeCtx, check: &str, reads: &[NodeId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Check).nodes(reads)?;
    let key = ids::check_main_key(check);
    let check = check.to_owned();
    element_node(ctx, CHECK, &key, inputs, move |i| build_check(i, &check))
}

/// `roof.forks.main`: the Stadium's peers, then the Roof's elements it measures.
pub fn forks_node(ctx: &NodeCtx, stadium_peers: &NodeId, roof: &[NodeId]) -> Result<Node, RoofError> {
    let inputs = Inputs::new(Layer::Check).node(stadium_peers)?.nodes(roof)?;
    element_node(ctx, FORKS, MAIN, inputs, build_forks)
}
