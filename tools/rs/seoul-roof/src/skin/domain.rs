//! `roof.skin_domain.l<k>`: the lobe's bounds less the slot (with the skin's tower set-back), the fins and the hub,
//! its course and head pencils, ray cells split at the creases, and its first course number.

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{FIN, Layer, SKIN_DOMAIN, SLOT};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use crate::spines::crown_id;
use seoul_core::facts::tower_key::TowerKey;

/// `roof.skin_domain.l<k>`.
pub fn domain_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(SKIN_DOMAIN, &ids::lobe_key(k))
}

/// A lobe's skin domain (P15's `SkinDomain`).
pub fn build_domain(_inputs: &BuildInputs, _lobe: u32) -> BuildResult<()> {
    unported(SKIN_DOMAIN)
}

/// `roof.skin_domain.l<k>`: every lobe's lines (for the numbering), the shell, the slots and fins in seat order, then
/// the crown (the hub).
pub fn domain_node(ctx: &NodeCtx, k: u32, lobes: &[u32], towers: &[TowerKey]) -> Result<Node, RoofError> {
    let lines = lobes.iter().map(|&l| lines_id(l)).collect::<Result<Vec<_>, _>>()?;
    let per = |kind| {
        towers
            .iter()
            .map(|&t| tower_kind_id(kind, t))
            .collect::<Result<Vec<_>, _>>()
    };
    let inputs = Inputs::new(Layer::Fill)
        .nodes(&lines)?
        .node(&shell_id()?)?
        .nodes(&per(SLOT)?)?
        .nodes(&per(FIN)?)?
        .node(&crown_id()?)?;
    element_node(ctx, SKIN_DOMAIN, &ids::lobe_key(k), inputs, move |i| build_domain(i, k))
}
