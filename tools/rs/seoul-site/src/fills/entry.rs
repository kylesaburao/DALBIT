//! `site.entry.<part>` (layer 3, package S4): the entry plaza on the arrival axis (`seoul_landscape_entry`): its
//! paving with the bollards across the boulevard's end ([`paving`]), the borders over the ring's cut courses, the
//! brass axis line and the wordmark inlay ([`marks`]), and the totem ([`totem`]).

pub mod marks;
pub mod paving;
pub mod totem;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{ENTRY, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.entry.<key>` (`key` one of `names::ids::ENTRY_PARTS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(ENTRY, key)
}

/// The build of part `key`, reading `reads` (`fills::primaries`).
pub fn build(_key: &str, _reads: &[NodeId], _inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(ENTRY)
}

/// `seoul.site.entry.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    let (k, r) = (key.to_owned(), reads.to_vec());
    element_node(ctx, ENTRY, key, inputs, move |i: &BuildInputs| build(&k, &r, i))
}
