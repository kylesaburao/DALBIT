//! One `register_*` per layer of section 5 (one graph per layer, shared by every section). Each adds Production's
//! nodes of its layer to that layer's graph from a plan the binary enumerates: the compounds, members, rings and hangs
//! for layer 1, and for the later layers the keys and reads it found in the earlier layers' outputs. A node's input
//! from an earlier layer is a source item of the same id text (`names::ids::link`), which the binary adds with the
//! producer's output hash. The pages (section 5's P) are no nodes.

use graph::{Graph, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;

use crate::anchors::anchors_node;
use crate::checks::{check_main_node, check_node};
use crate::compound_index::compound_index_node;
use crate::compounds::floor::{CompoundFloorSpec, compound_floor_node};
use crate::compounds::rows::{CompoundSpec, compound_node};
use crate::error::ProductionError;
use crate::fixtures::model::{FixtureSpec, fixture_node, sensor_node};
use crate::frame::portal_node;
use crate::lines::posts::laser_post_node;
use crate::lines::ring_lines::{RingLinesSpec, ring_lines_node};
use crate::lines::strips::{StripsSpec, strips_node};
use crate::node::NodeCtx;
use crate::nodes::{Member, all_node, envelope_node};
use crate::rig::cross::cross_node;
use crate::rig::hangers::hangers_node;
use crate::rig::pa::pa_node;
use crate::rig::rings::ring_node;
use crate::risers::{riser_node, risers_node};
use crate::show::fixturelist::{FixtureRowsSpec, fixture_rows_node};
use crate::show::laserrows::laser_sets_node;
use crate::show::monitors::monitors_node;
use crate::show::spots::{detail_node, sound_node, spots_node};

/// A portal member node's id and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PortalSpec {
    /// The member's archive id.
    pub member: String,
    /// The source items its envelope node reads.
    pub sources: Vec<SourceId>,
}

/// A sensor node's id and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SensorSpec {
    /// The sensor's or monitor's archive id.
    pub id: String,
    /// The source items it reads (its archive object).
    pub sources: Vec<SourceId>,
}

/// Layer 1: the compounds, the portal, the rings and the PA hangs.
#[derive(Clone, Debug, Default)]
pub struct InterfacePlan {
    /// The archive objects the compound index reads.
    pub compound_sources: Vec<SourceId>,
    /// The compounds in order, each with the archive objects its floor reads.
    pub compounds: Vec<CompoundFloorSpec>,
    /// The archive objects every riser reads (the shafts, the cable routes, the stage).
    pub riser_sources: Vec<SourceId>,
    /// The portal's members (`nodes::members`), for the envelope nodes.
    pub members: Vec<Member>,
    /// The portal member nodes.
    pub portal: Vec<PortalSpec>,
    /// The rings' ids, in order.
    pub rings: Vec<String>,
    /// The source items every ring reads.
    pub ring_sources: Vec<SourceId>,
    /// The source items the cross members read.
    pub cross_sources: Vec<SourceId>,
    /// The PA hangs' numbers, in order.
    pub hangs: Vec<u32>,
    /// The source items every PA hang reads.
    pub pa_sources: Vec<SourceId>,
}

/// Layer 2: the hangers.
#[derive(Clone, Debug, Default)]
pub struct PrimaryPlan {
    /// The towers' keys in seat order (their spine curves).
    pub towers: Vec<TowerKey>,
    /// The rings' ids, in order.
    pub rings: Vec<String>,
    /// The source items the hangers read (the archive's primary hangers).
    pub sources: Vec<SourceId>,
}

/// Layer 3: the show tables and the fixture models.
#[derive(Clone, Debug, Default)]
pub struct TablesPlan {
    /// The source items the spots read.
    pub spots_sources: Vec<SourceId>,
    /// The source items the Detail table reads.
    pub detail_sources: Vec<SourceId>,
    /// The source items the monitors read.
    pub monitors_sources: Vec<SourceId>,
    /// The PA hangs' numbers, in order.
    pub hangs: Vec<u32>,
    /// The source items the sound points read.
    pub sound_sources: Vec<SourceId>,
    /// The source items the laser sets read.
    pub laser_sources: Vec<SourceId>,
    /// The fixture rows' reads.
    pub fixture_rows: FixtureRowsSpec,
    /// The fixture models.
    pub fixtures: Vec<FixtureSpec>,
    /// The sensor and monitor models.
    pub sensors: Vec<SensorSpec>,
}

/// Layer 4: the fills.
#[derive(Clone, Debug, Default)]
pub struct FillPlan {
    /// The compound models.
    pub compounds: Vec<CompoundSpec>,
    /// The live laser posts' numbers.
    pub posts: Vec<u32>,
    /// The rings' underside lines.
    pub ring_lines: Vec<RingLinesSpec>,
    /// The LED strip runs.
    pub strips: Vec<StripsSpec>,
}

/// Layer 5: the show data.
#[derive(Clone, Debug, Default)]
pub struct ShowPlan {
    /// The rings' ids, in order.
    pub rings: Vec<String>,
    /// The source items the anchors read.
    pub sources: Vec<SourceId>,
}

/// One element's check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementCheck {
    /// The check (its id after `production.`).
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

/// Layer 6: the checks.
#[derive(Clone, Debug, Default)]
pub struct CheckPlan {
    /// The per-element checks.
    pub element_checks: Vec<ElementCheck>,
    /// The whole-section checks.
    pub main_checks: Vec<MainCheck>,
}

/// Adds layer 1's nodes.
pub fn register_interface(g: &mut Graph, ctx: &NodeCtx, plan: &InterfacePlan) -> Result<(), ProductionError> {
    g.add_node(compound_index_node(ctx, &plan.compound_sources)?)?;
    for spec in &plan.compounds {
        g.add_node(compound_floor_node(ctx, spec)?)?;
        g.add_node(riser_node(ctx, spec.n, &plan.riser_sources)?)?;
    }
    let numbers: Vec<u32> = plan.compounds.iter().map(|c| c.n).collect();
    g.add_node(risers_node(ctx, &numbers)?)?;
    for m in &plan.members {
        g.add_node(envelope_node(m, ctx.code)?)?;
    }
    g.add_node(all_node(&plan.members, ctx.code)?)?;
    for p in &plan.portal {
        g.add_node(portal_node(ctx, &p.member, &p.sources)?)?;
    }
    for r in &plan.rings {
        g.add_node(ring_node(ctx, r, &plan.ring_sources)?)?;
    }
    g.add_node(cross_node(ctx, &plan.rings, &plan.cross_sources)?)?;
    for &n in &plan.hangs {
        g.add_node(pa_node(ctx, n, &plan.rings, &plan.pa_sources)?)?;
    }
    Ok(())
}

/// Adds layer 2's node.
pub fn register_primary(g: &mut Graph, ctx: &NodeCtx, plan: &PrimaryPlan) -> Result<(), ProductionError> {
    g.add_node(hangers_node(ctx, &plan.towers, &plan.rings, &plan.sources)?)?;
    Ok(())
}

/// Adds layer 3's nodes.
pub fn register_tables(g: &mut Graph, ctx: &NodeCtx, plan: &TablesPlan) -> Result<(), ProductionError> {
    g.add_node(spots_node(ctx, &plan.spots_sources)?)?;
    g.add_node(detail_node(ctx, &plan.detail_sources)?)?;
    g.add_node(monitors_node(ctx, &plan.monitors_sources)?)?;
    g.add_node(sound_node(ctx, &plan.hangs, &plan.sound_sources)?)?;
    g.add_node(laser_sets_node(ctx, &plan.laser_sources)?)?;
    g.add_node(fixture_rows_node(ctx, &plan.fixture_rows)?)?;
    for spec in &plan.fixtures {
        g.add_node(fixture_node(ctx, spec)?)?;
    }
    for s in &plan.sensors {
        g.add_node(sensor_node(ctx, &s.id, &s.sources)?)?;
    }
    Ok(())
}

/// Adds layer 4's nodes.
pub fn register_fill(g: &mut Graph, ctx: &NodeCtx, plan: &FillPlan) -> Result<(), ProductionError> {
    for spec in &plan.compounds {
        g.add_node(compound_node(ctx, spec)?)?;
    }
    for &n in &plan.posts {
        g.add_node(laser_post_node(ctx, n)?)?;
    }
    for spec in &plan.ring_lines {
        g.add_node(ring_lines_node(ctx, spec)?)?;
    }
    for spec in &plan.strips {
        g.add_node(strips_node(ctx, spec)?)?;
    }
    Ok(())
}

/// Adds layer 5's node.
pub fn register_show(g: &mut Graph, ctx: &NodeCtx, plan: &ShowPlan) -> Result<(), ProductionError> {
    g.add_node(anchors_node(ctx, &plan.rings, &plan.sources)?)?;
    Ok(())
}

/// Adds layer 6's nodes.
pub fn register_check(g: &mut Graph, ctx: &NodeCtx, plan: &CheckPlan) -> Result<(), ProductionError> {
    for c in &plan.element_checks {
        g.add_node(check_node(ctx, &c.check, &c.element, &c.reads)?)?;
    }
    for c in &plan.main_checks {
        g.add_node(check_main_node(ctx, &c.check, &c.reads)?)?;
    }
    Ok(())
}
