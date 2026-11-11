//! `roof.deck_cover.l<k>`: the lobe's cover polygon (less the hub, fins and the slot with the deck's tower depth) and
//! its bays (fan, strips).

use graph::{BuildInputs, Node, NodeId};

use crate::error::RoofError;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::kinds::{DECK_COVER, FIN, Layer, SLOT};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::primaries::{shell_id, tower_kind_id};
use crate::spines::crown_id;
use seoul_core::facts::tower_key::TowerKey;

/// `roof.deck_cover.l<k>`.
pub fn cover_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(DECK_COVER, &ids::lobe_key(k))
}

/// A lobe's cover (P16's `DeckCover`).
pub fn build_cover(_inputs: &BuildInputs, _lobe: u32) -> BuildResult<()> {
    unported(DECK_COVER)
}

/// `roof.deck_cover.l<k>`: the lobe's lines, the shell, the crown (the hub), then the fins and slots in seat order.
pub fn cover_node(ctx: &NodeCtx, k: u32, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let per = |kind| {
        towers
            .iter()
            .map(|&t| tower_kind_id(kind, t))
            .collect::<Result<Vec<_>, _>>()
    };
    let inputs = Inputs::new(Layer::Fill)
        .node(&lines_id(k)?)?
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .nodes(&per(FIN)?)?
        .nodes(&per(SLOT)?)?;
    element_node(ctx, DECK_COVER, &ids::lobe_key(k), inputs, move |i| build_cover(i, k))
}
