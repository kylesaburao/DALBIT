//! One `register_*` per layer (design section 5; one graph per layer). Each adds the Stadium's nodes of its layer to
//! that layer's graph from a plan the binary enumerates: the keys, and the keep-out tiles and reads it found in the
//! outputs of the layers before. A node's input from an earlier layer is a source item of the same id text
//! (`names::ids::link`), which the binary adds with the producer's output hash; a same-layer read of another
//! section's node is a node input.

mod plans;

pub use plans::*;

use graph::Graph;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::StadiumError;
use crate::names::ids;
use crate::node::NodeCtx;
use crate::{
    checks, djgear, djsets, drum, entrances, floor, forks, innerwall, interfaces, joint, keepouts, lobby, nodes, plan,
    show, stage, wall,
};

/// Adds layer 1's nodes: the joints (the towers' joint nodes in `TOWER_NAMES` order), then the plan.
pub fn register_interface(g: &mut Graph, ctx: &NodeCtx, plan: &InterfacePlan) -> Result<(), StadiumError> {
    let [a, b, c] = TowerKey::ALL;
    let joints = [ids::towers_joint(a)?, ids::towers_joint(b)?, ids::towers_joint(c)?];
    g.add_node(nodes::joints_all_node(joints)?)?;
    let consts = &plan.consts;
    g.add_node(plan::spans::node(ctx, consts)?)?;
    g.add_node(plan::screens::node(ctx, consts)?)?;
    g.add_node(plan::grid::node(ctx, consts)?)?;
    g.add_node(plan::drum_plan::node(ctx, consts)?)?;
    g.add_node(plan::openings::node(ctx, &plan.pages, consts)?)?;
    g.add_node(plan::omitted::node(ctx, consts)?)?;
    g.add_node(entrances::specs::node(ctx, consts)?)?;
    Ok(())
}

/// Adds layer 2's nodes.
pub fn register_primary(g: &mut Graph, ctx: &NodeCtx, plan: &PrimaryPlan) -> Result<(), StadiumError> {
    let consts = &plan.consts;
    g.add_node(keepouts::node(ctx, consts)?)?;
    for m in &plan.mouths {
        g.add_node(forks::beam::node(ctx, m, consts)?)?;
    }
    g.add_node(forks::bearings::node(ctx, &plan.mouths)?)?;
    for &t in &plan.towers {
        g.add_node(joint::block::node(ctx, t, consts)?)?;
        g.add_node(joint::band::node(ctx, t, consts)?)?;
    }
    for &k in &plan.facets {
        g.add_node(wall::ring::node(ctx, k, consts)?)?;
    }
    for &n in &plan.piers {
        g.add_node(wall::pier::node(ctx, n, consts)?)?;
    }
    for &n in &plan.joint_beams {
        g.add_node(wall::joint_beam::node(ctx, n, consts)?)?;
    }
    for &k in &plan.arch_facets {
        g.add_node(wall::arch_beam::node(ctx, k, consts)?)?;
    }
    for &n in &plan.saddles {
        g.add_node(wall::saddle::node(ctx, n, consts)?)?;
    }
    for &n in &plan.well_heads {
        g.add_node(floor::heads::node(ctx, n, consts)?)?;
    }
    for &n in &plan.riser_trims {
        g.add_node(floor::trims::node(ctx, n, consts)?)?;
    }
    g.add_node(stage::node(ctx, consts)?)?;
    g.add_node(djsets::node(ctx, consts)?)?;
    g.add_node(interfaces::node(ctx, consts)?)?;
    Ok(())
}

/// Adds layer 3's nodes.
pub fn register_tables(g: &mut Graph, ctx: &NodeCtx, plan: &TablesPlan) -> Result<(), StadiumError> {
    let consts = &plan.consts;
    let keys: Vec<String> = plan.mouths.iter().map(|m| m.mouth.clone()).collect();
    for m in &plan.mouths {
        g.add_node(forks::lattice::node(ctx, &m.mouth, consts)?)?;
        g.add_node(forks::land::node(ctx, &m.mouth, m.towers, consts)?)?;
        g.add_node(forks::branches::node(ctx, &m.mouth, &m.ends, &m.branch_tiles, consts)?)?;
        g.add_node(forks::tie::node(ctx, &m.mouth, &m.tie_tiles, consts)?)?;
        for side in [ids::CCW, ids::CW] {
            g.add_node(forks::strips::node(ctx, &m.mouth, side, consts)?)?;
        }
    }
    for p in &plan.feet {
        g.add_node(forks::knuckle::node(ctx, p.n, &p.mouth, &p.tiles, consts)?)?;
    }
    for p in &plan.shoes {
        g.add_node(forks::shoe::node(ctx, p.n, &p.mouth, &p.tiles, consts)?)?;
    }
    for p in &plan.nodes {
        g.add_node(forks::nodes::node(ctx, p.n, &p.mouth, consts)?)?;
    }
    g.add_node(forks::face_cuts::node(ctx, &keys)?)?;
    Ok(())
}

/// Adds layer 4's nodes.
pub fn register_fill(g: &mut Graph, ctx: &NodeCtx, plan: &FillPlan) -> Result<(), StadiumError> {
    let c = &plan.consts;
    for e in &plan.drum_bays {
        g.add_node(drum::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.end_screens {
        g.add_node(drum::screen::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.columns {
        g.add_node(drum::column::node(ctx, &e.key, &e.tiles, c)?)?;
    }
    for e in &plan.wall_bases {
        g.add_node(drum::base::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.wall_base_cores {
        g.add_node(drum::base::core_node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.floor_audience {
        g.add_node(floor::slab::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.floor_rings {
        g.add_node(floor::ring::node(ctx, e.key, &e.tiles, c)?)?;
    }
    g.add_node(floor::runner::node(ctx, &plan.floor_runner, c)?)?;
    for e in &plan.inlays {
        g.add_node(floor::inlays::node(ctx, &e.key, &e.tiles, c)?)?;
    }
    for e in &plan.entrances {
        g.add_node(entrances::node(ctx, &e.key, &e.tiles, c)?)?;
    }
    g.add_node(lobby::node(ctx, &plan.lobby, c)?)?;
    for &n in &plan.dj_sets {
        g.add_node(djgear::node(ctx, n, c)?)?;
    }
    for e in &plan.louvres {
        g.add_node(wall::louvre::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.bands {
        g.add_node(wall::band::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for e in &plan.panes {
        g.add_node(wall::pane::node(ctx, e.key, &e.tiles, c)?)?;
    }
    g.add_node(innerwall::piers::set_node(ctx, &plan.innerwall_piers, c)?)?;
    for e in &plan.innerwalls {
        g.add_node(innerwall::wall::node(ctx, e.key, &e.tiles, c)?)?;
    }
    for &n in &plan.inner_piers {
        g.add_node(innerwall::piers::node(ctx, n, c)?)?;
    }
    for s in &plan.glass {
        g.add_node(forks::glass::node(ctx, &s.mouth, s.cell, &s.tiles, c)?)?;
    }
    Ok(())
}

/// Adds layer 5's nodes.
pub fn register_show(g: &mut Graph, ctx: &NodeCtx, plan: &ShowPlan) -> Result<(), StadiumError> {
    for s in &plan.wall_lines {
        g.add_node(show::runs::node(ctx, &s.role, s.n, &s.strips, &plan.consts)?)?;
    }
    g.add_node(show::fork_runs::node(ctx, &plan.fork_lines, &plan.consts)?)?;
    Ok(())
}

/// Adds layer 6's nodes.
pub fn register_check(g: &mut Graph, ctx: &NodeCtx, plan: &CheckPlan) -> Result<(), StadiumError> {
    for c in &plan.element_checks {
        g.add_node(checks::node(ctx, &c.check, &c.element, &c.reads)?)?;
    }
    for c in &plan.main_checks {
        g.add_node(checks::main_node(ctx, &c.check, &c.reads)?)?;
    }
    Ok(())
}
