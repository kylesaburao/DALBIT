//! `roof.deck_cover.l<k>` (`seoul_roof_deck_cover.py`): the lobe's cover outline ([`crate::deck::outline`]) and its
//! bays ([`crate::deck::bays`]).
//!
//! Decision 3 (design row C8): the slot is a keep-out for the deck. The tower chords are the seat's edge chain, the
//! slot's outer boundary (decision 2), so a cover face `TOWER_DEPTH` inside them clears the slot by construction;
//! [`slot_clear`] asserts it against the slot keep-outs at the deck's heights (a `deck-cover` FAIL at source).

use geom::{Solid, Vec2};
use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;
use poly::locate::polys_meet;
use seoul_core::consts::RoofDims;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roofshell::{ShellData, ShellEval};
use serde::{Deserialize, Serialize};

use crate::deck::bays::{Bay, bays};
use crate::deck::consts::{DeckRules, kit_sources};
pub use crate::deck::outline::{CoverPoint, Face2, Hub, clip, faces, meet, outline};
use crate::element::ElementOut;
use crate::error::RoofError;
use crate::lattice::lines::LobeLines;
use crate::lattice::lines_id;
use crate::names::ids;
use crate::names::keepout::{HUB, SLOT, class};
use crate::names::kinds::{DECK_COVER, Layer, SLOT as SLOT_KIND};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::slot::SlotLines;
use crate::primaries::{shell_id, tower_kind_id};
use crate::ribs::reads::read;
use crate::spines::crown::CrownFacts;
use crate::spines::crown_id;

/// A lobe's cover (node `roof.deck_cover.l<k>`'s facts): its outline, counter-clockwise, and its runs' bays in order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DeckCover {
    /// The lobe.
    pub lobe: u32,
    /// The outline.
    pub outline: Vec<CoverPoint>,
    /// The bays: the first family's from the spine's, then the strips.
    pub bays: Vec<Bay>,
}

/// Asserts the cover meets no `slot` keep-out over the deck's heights `(z0, z1)` (module doc; decision 3).
pub fn slot_clear(outline: &[CoverPoint], slots: &[KeepOut], (z0, z1): (f64, f64)) -> Result<(), RoofError> {
    let poly: Vec<Vec2> = outline.iter().map(|c| c.p).collect();
    for k in slots {
        let Solid::Prism(p) = k.solid() else {
            return Err(RoofError::Fact("deck cover: a slot keep-out that isn't a plan prism"));
        };
        let (a, b) = p.z_range();
        if a < z1 && b > z0 && polys_meet(&poly, p.polygon()) {
            return Err(RoofError::Fact(
                "deck-cover: a slot keep-out reaches inside the deck's cover",
            ));
        }
    }
    Ok(())
}

/// The deck's heights over a cover: S at its corners, from the lowest to the highest plus `DECK_T`.
pub fn deck_heights(shell: &ShellData, outline: &[CoverPoint]) -> Result<(f64, f64), RoofError> {
    let (mut lo, mut hi) = (f64::INFINITY, f64::NEG_INFINITY);
    for c in outline {
        let z = shell.height(c.p)?;
        lo = lo.min(z);
        hi = hi.max(z);
    }
    Ok((lo, hi + RoofDims::DECK_T))
}

/// The hub's circle from the crown's `hub` keep-out.
pub fn hub_of(keep_outs: &[KeepOut]) -> Result<Hub, RoofError> {
    let hub = class(HUB)?;
    keep_outs
        .iter()
        .filter(|k| *k.class() == hub)
        .find_map(|k| match k.solid() {
            Solid::Cylinder(c) => Some(Hub {
                c: c.frame().position.plan(),
                r: c.radius(),
            }),
            _ => None,
        })
        .ok_or(RoofError::Fact("deck cover: the crown reserves no hub cylinder"))
}

/// A lobe's cover from its lines, the shell, the hub and the slot keep-outs (module doc).
pub fn deck_cover(
    lines: &LobeLines,
    shell: &ShellData,
    hub: Hub,
    slots: &[KeepOut],
    rules: &DeckRules,
) -> Result<DeckCover, RoofError> {
    let outline = outline(&faces(&lines.bounds, hub, rules)?)?;
    slot_clear(&outline, slots, deck_heights(shell, &outline)?)?;
    let lobe = u32::try_from(lines.lobe).map_err(|_| RoofError::Fact("deck cover: a lobe index past u32"))?;
    let bays = bays(lines, shell, lobe, &outline)?;
    Ok(DeckCover { lobe, outline, bays })
}

/// `roof.deck_cover.l<k>`.
pub fn cover_id(k: u32) -> Result<NodeId, RoofError> {
    ids::roof(DECK_COVER, &ids::lobe_key(k))
}

/// A lobe's cover (module doc): no rows, no keep-outs.
pub fn build_cover(inputs: &BuildInputs, lobe: u32, towers: &[TowerKey]) -> BuildResult<DeckCover> {
    let lines: ElementOut<LobeLines> = read(inputs, &lines_id(lobe)?)?;
    let shell: ElementOut<ShellData> = read(inputs, &shell_id()?)?;
    let crown: ElementOut<CrownFacts> = read(inputs, &crown_id()?)?;
    let rules = DeckRules::from_inputs(inputs)?;
    let slot = class(SLOT)?;
    let mut slots = Vec::new();
    for &t in towers {
        let o: ElementOut<SlotLines> = read(inputs, &tower_kind_id(SLOT_KIND, t)?)?;
        slots.extend(o.keep_outs.into_iter().filter(|k| *k.class() == slot));
    }
    let cover = deck_cover(&lines.facts, &shell.facts, hub_of(&crown.keep_outs)?, &slots, &rules)?;
    Ok(ElementOut {
        rows: seoul_core::ElementRows::new(
            seoul_core::ElementId::new(cover_id(lobe)?.as_str()).map_err(RoofError::from)?,
        ),
        keep_outs: Vec::new(),
        facts: cover,
        layout: (),
    })
}

/// `roof.deck_cover.l<k>`: the lobe's lines, the shell, the crown (the hub), the slots in seat order, then Kit.Detail's
/// values.
pub fn cover_node(ctx: &NodeCtx, k: u32, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let slots = towers
        .iter()
        .map(|&t| tower_kind_id(SLOT_KIND, t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Fill)
        .node(&lines_id(k)?)?
        .node(&shell_id()?)?
        .node(&crown_id()?)?
        .nodes(&slots)?
        .sources(&kit_sources()?);
    let towers = towers.to_vec();
    element_node(ctx, DECK_COVER, &ids::lobe_key(k), inputs, move |i| {
        build_cover(i, k, &towers)
    })
}
