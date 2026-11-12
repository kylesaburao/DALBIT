//! One `register_*` per layer (design section 10, ruling 1: one graph per layer). Each adds the Roof's nodes of its
//! layer to that layer's graph from a plan the binary enumerates: the towers and mouths for layer 2, and for the fills
//! and checks the keys and reads it found in the outputs of the layers before. A node's input from an earlier layer
//! is a source item of the same id text (`names::ids::link`), which the binary adds with the producer's output hash.

use graph::{Graph, NodeId, SourceId};
use seoul_core::facts::PeerSection;
use seoul_core::facts::tower_key::TowerKey;

use crate::deck::cover::cover_node;
use crate::deck::run::{RunSpec, run_node};
use crate::error::RoofError;
use crate::names::ids;
use crate::names::kinds::PEERS;
use crate::node::NodeCtx;
use crate::ribs::RibKey;
use crate::ribs::cross::{CrossSpec, cross_node};
use crate::ribs::frames::{RibFrameSpec, crossings_node, ribframes_node};
use crate::ribs::nodes::{NodesSpec, nodes_node};
use crate::ribs::parts::{RibSpec, rib_node};
use crate::skin::caps::{cap_node, crown_node};
use crate::skin::domain::domain_node;
use crate::skin::lay::{BaySpec, high_node, low_node};
use crate::{checks, edges, envelopes, facts, lattice, peers, primaries, spines};

/// Layer 1: the page peers, the trusses and the band.
#[derive(Clone, Debug, Default)]
pub struct InterfacePlan {
    /// Each section's page files, as one source item.
    pub pages: Vec<(PeerSection, SourceId)>,
    /// The archive's radial truss chords.
    pub chords: Vec<SourceId>,
}

/// Layer 2: the towers, mouths and their reads.
#[derive(Clone, Debug)]
pub struct PrimaryPlan {
    /// The towers' keys in seat order.
    pub towers: Vec<TowerKey>,
    /// The mouths other than the arrival, each its two towers.
    pub mouths: Vec<[TowerKey; 2]>,
    /// The arrival mouth's two towers.
    pub arrival: [TowerKey; 2],
    /// The source items the primaries read (Kit fields, `context_plan` constants).
    pub consts: Vec<SourceId>,
}

/// The envelopes layer.
#[derive(Clone, Debug, Default)]
pub struct EnvelopesPlan {
    /// The towers' keys in seat order.
    pub towers: Vec<TowerKey>,
}

/// Layer 3: the fills, keyed from the earlier layers' outputs.
#[derive(Clone, Debug, Default)]
pub struct FillPlan {
    /// The towers' keys in seat order.
    pub towers: Vec<TowerKey>,
    /// The lobes.
    pub lobes: Vec<u32>,
    /// The source items the fills read (Kit fields).
    pub consts: Vec<SourceId>,
    /// The rib frames.
    pub ribframes: Vec<RibFrameSpec>,
    /// The node groups.
    pub nodes: Vec<NodesSpec>,
    /// The ribs.
    pub ribs: Vec<RibSpec>,
    /// The cross pieces, per lobe.
    pub cross: Vec<CrossSpec>,
    /// The low skin bays.
    pub skin_low: Vec<BaySpec>,
    /// The high skin bays.
    pub skin_high: Vec<BaySpec>,
    /// The deck runs.
    pub deck_runs: Vec<RunSpec>,
}

/// One element's check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementCheck {
    /// The check (its id after `roof.`).
    pub check: String,
    /// The element.
    pub element: NodeId,
    /// What else it reads.
    pub reads: Vec<NodeId>,
}

/// A whole-section check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MainCheck {
    /// The check.
    pub check: String,
    /// What it reads.
    pub reads: Vec<NodeId>,
}

/// Layer 4: the checks.
#[derive(Clone, Debug, Default)]
pub struct CheckPlan {
    /// The contact pairs, numbered.
    pub contacts: Vec<(u32, NodeId, NodeId)>,
    /// The per-element checks.
    pub element_checks: Vec<ElementCheck>,
    /// The whole-section checks.
    pub main_checks: Vec<MainCheck>,
    /// The Roof elements the fork clearances measure (no forks node when empty).
    pub forks: Vec<NodeId>,
}

/// Adds layer 1's Roof nodes.
pub fn register_interface(g: &mut Graph, ctx: &NodeCtx, plan: &InterfacePlan) -> Result<(), RoofError> {
    for (section, page) in &plan.pages {
        g.add_node(peers::node(ctx, *section, page)?)?;
    }
    g.add_node(primaries::trusses_node(ctx, &plan.chords)?)?;
    g.add_node(primaries::band_node(ctx)?)?;
    Ok(())
}

/// Adds layer 2's nodes.
pub fn register_primary(g: &mut Graph, ctx: &NodeCtx, plan: &PrimaryPlan) -> Result<(), RoofError> {
    let towers = &plan.towers;
    for &t in towers {
        g.add_node(primaries::tower_node(ctx, t)?)?;
        g.add_node(primaries::slot_node(ctx, t)?)?;
        g.add_node(primaries::keepoff_node(ctx, t)?)?;
        g.add_node(primaries::seat_node(ctx, t)?)?;
        g.add_node(spines::spine_curve_node(ctx, t)?)?;
        g.add_node(spines::spine_node(ctx, t, &plan.consts)?)?;
        g.add_node(edges::tower_edge_node(ctx, t)?)?;
        g.add_node(edges::spine_lights_node(ctx, t)?)?;
    }
    g.add_node(primaries::shell_node(ctx, towers)?)?;
    g.add_node(spines::spine_crown_node(ctx, towers, &plan.consts)?)?;
    g.add_node(edges::end_frames_node(ctx)?)?;
    for &ab in &plan.mouths {
        g.add_node(edges::mouth_node(ctx, ab, &plan.consts)?)?;
    }
    g.add_node(edges::arrival_node(ctx, plan.arrival, &plan.consts)?)?;
    g.add_node(facts::node(ctx, towers)?)?;
    Ok(())
}

/// Adds the envelopes layer's node.
pub fn register_envelopes(g: &mut Graph, ctx: &NodeCtx, plan: &EnvelopesPlan) -> Result<(), RoofError> {
    g.add_node(envelopes::node(ctx, &plan.towers)?)?;
    Ok(())
}

/// Adds layer 3's nodes.
pub fn register_fill(g: &mut Graph, ctx: &NodeCtx, plan: &FillPlan) -> Result<(), RoofError> {
    for &k in &plan.lobes {
        g.add_node(lattice::lines_node(ctx, k)?)?;
        let ribs: Vec<RibKey> = plan.ribframes.iter().map(|r| r.rib).filter(|r| r.lobe == k).collect();
        g.add_node(crossings_node(ctx, k, &ribs)?)?;
        g.add_node(domain_node(ctx, k, &plan.lobes, &plan.towers)?)?;
        g.add_node(cover_node(ctx, k, &plan.towers)?)?;
    }
    for spec in &plan.ribframes {
        g.add_node(ribframes_node(ctx, spec)?)?;
    }
    for spec in &plan.nodes {
        g.add_node(nodes_node(ctx, spec)?)?;
    }
    for spec in &plan.ribs {
        g.add_node(rib_node(ctx, spec)?)?;
    }
    for spec in &plan.cross {
        g.add_node(cross_node(ctx, spec)?)?;
    }
    for spec in &plan.skin_low {
        g.add_node(low_node(ctx, spec)?)?;
    }
    for spec in &plan.skin_high {
        g.add_node(high_node(ctx, spec)?)?;
    }
    for (i, &t) in plan.towers.iter().enumerate() {
        let i = u32::try_from(i).map_err(|_| RoofError::Fact("too many towers"))?;
        g.add_node(cap_node(ctx, t, i)?)?;
    }
    g.add_node(crown_node(ctx, &plan.towers)?)?;
    for spec in &plan.deck_runs {
        g.add_node(run_node(ctx, spec)?)?;
    }
    Ok(())
}

/// Adds layer 4's nodes.
pub fn register_check(g: &mut Graph, ctx: &NodeCtx, plan: &CheckPlan) -> Result<(), RoofError> {
    for (n, a, b) in &plan.contacts {
        g.add_node(checks::contacts_node(ctx, *n, a, b)?)?;
    }
    for c in &plan.element_checks {
        g.add_node(checks::check_node(ctx, &c.check, &c.element, &c.reads)?)?;
    }
    for c in &plan.main_checks {
        g.add_node(checks::check_main_node(ctx, &c.check, &c.reads)?)?;
    }
    if !plan.forks.is_empty() {
        let stadium = ids::roof(PEERS, ids::peer_key(PeerSection::Stadium))?;
        g.add_node(checks::forks_node(ctx, &stadium, &plan.forks)?)?;
    }
    Ok(())
}
