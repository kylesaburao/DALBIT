//! `site.lawn.main` (layer 3, package S4): the lawn: east-west strips stepped under the walks and a polar ring past
//! the plaza's edge, over the grounds and the ground's run east (`lawn`, `lawn_rows`, `lawn_keep_out`, [`strips`]); it
//! reserves `lawn` (its tops, through `fills::out`).

pub mod strips;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::finish_keys;
use crate::fills::plaza::slab::{LAWN_PLACEMENT, lay, start};
use crate::names::ids;
use crate::names::kinds::{LAWN, Layer};
use crate::names::rows::finish::F_LAWN;
use crate::names::rows::role;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use seoul_core::finishes::FinishSet;

/// The finish the lawn lays.
pub const FINISHES: [&str; 1] = [F_LAWN];

/// `seoul.site.lawn.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(LAWN, key)
}

/// The build, reading `reads` (`fills::primaries`).
pub fn build(key: &str, reads: &[NodeId], inputs: &BuildInputs) -> BuildResult<FillFacts> {
    let (s, rules, mut out) = start(LAWN, key, reads, inputs)?;
    lay(&mut out, role::LAWN, LAWN_PLACEMENT, &strips::lawn(&s, &rules)?)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(out.finish(FillFacts::default(), &swatches, &s.facts.district)?)
}

/// `seoul.site.lawn.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let (k, r) = (key.to_owned(), reads.to_vec());
    element_node(ctx, LAWN, key, inputs, move |i: &BuildInputs| build(&k, &r, i))
}
