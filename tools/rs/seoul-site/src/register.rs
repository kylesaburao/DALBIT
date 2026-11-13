//! One `register_*` per layer (design section 4; one graph per layer). Each adds the Site's nodes of its layer to that
//! layer's graph from a plan the binary enumerates: the keys, and for the pieces and checks the tiles and reads it
//! found in the outputs of the layers before. A node's input from an earlier layer is a source item of the same id text
//! (`names::ids::link`), which the binary adds with the producer's output hash.

use graph::{Graph, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;

use crate::error::SiteError;
use crate::names::ids::{self, OpeningName};
use crate::node::NodeCtx;
use crate::primaries::footprint::FootprintSource;
use crate::{checks, fills, inputs, pieces, primaries};

/// Layer 1: each input's source items.
#[derive(Clone, Debug, Default)]
pub struct InterfacePlan {
    /// `page.DistrictPlan`.
    pub district: Vec<SourceId>,
    /// `page.Site` (the held District block).
    pub district_block: Vec<SourceId>,
    /// `page.Below`.
    pub openings: Vec<SourceId>,
    /// The frames' datum items and the archive objects the Site reads.
    pub archive: Vec<SourceId>,
}

/// Layer 2: the towers, where their footprints come from and the source items the primaries read.
#[derive(Clone, Debug)]
pub struct PrimaryPlan {
    /// The towers' keys, in `TOWER_NAMES` order.
    pub towers: Vec<TowerKey>,
    /// The footprints' stage.
    pub footprints: FootprintSource,
    /// The source items (Kit fields, archive objects).
    pub consts: Vec<SourceId>,
}

/// Layer 3: the keys found in the inputs.
#[derive(Clone, Debug, Default)]
pub struct FillPlan {
    /// The towers' keys, in `TOWER_NAMES` order.
    pub towers: Vec<TowerKey>,
    /// The forecourt strips the frame gives (`names::ids::FORECOURTS`' members).
    pub forecourts: Vec<u32>,
    /// The exits' serials, in the archive's order.
    pub exits: Vec<u32>,
    /// The towers whose street door gets an entrance court (`site.entrance_court.<T>`, Stage B), in `TOWER_NAMES`
    /// order.
    pub courts: Vec<TowerKey>,
    /// The openings whose door opens onto the site with no head over them (`site.approach.<opening>`).
    pub approaches: Vec<OpeningName>,
    /// The source items the fills read (Kit fields).
    pub consts: Vec<SourceId>,
}

/// Layer 4: the pieces' reads.
#[derive(Clone, Debug, Default)]
pub struct PiecesPlan {
    /// The towers' keys, in `TOWER_NAMES` order.
    pub towers: Vec<TowerKey>,
    /// The fills that lay paths, then the `paved` tiles the lamps read.
    pub lamps: Vec<NodeId>,
    /// The `paved` and `lawn` tiles the groves read.
    pub groves: Vec<NodeId>,
    /// The source items the pieces read (Kit fields).
    pub consts: Vec<SourceId>,
}

/// One element's check.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ElementCheck {
    /// The check (its id after `site.`).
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

/// Layer 5: the checks.
#[derive(Clone, Debug, Default)]
pub struct CheckPlan {
    /// The per-element checks.
    pub element_checks: Vec<ElementCheck>,
    /// The whole-section checks.
    pub main_checks: Vec<MainCheck>,
}

/// Adds layer 1's nodes.
pub fn register_interface(g: &mut Graph, ctx: &NodeCtx, plan: &InterfacePlan) -> Result<(), SiteError> {
    g.add_node(inputs::district::node(ctx, &plan.district)?)?;
    g.add_node(inputs::district_block::node(ctx, &plan.district_block)?)?;
    g.add_node(inputs::openings::node(ctx, &plan.openings)?)?;
    g.add_node(inputs::archive::node(ctx, &plan.archive)?)?;
    Ok(())
}

/// Adds layer 2's nodes: the footprints, drum and columns, the openings and heads, then the frame and the plate.
pub fn register_primary(g: &mut Graph, ctx: &NodeCtx, plan: &PrimaryPlan) -> Result<(), SiteError> {
    for &t in &plan.towers {
        g.add_node(primaries::footprint::node(ctx, t, plan.footprints, &plan.consts)?)?;
    }
    let footprints = primaries::footprint_ids(&plan.towers)?;
    g.add_node(primaries::drum::node(ctx)?)?;
    g.add_node(primaries::columns::node(ctx)?)?;
    for o in ids::OPENINGS {
        g.add_node(primaries::opening::node(ctx, o, &footprints)?)?;
    }
    let mut heads = Vec::new();
    for h in ids::HEADS {
        g.add_node(primaries::head::node(ctx, h, &footprints)?)?;
        heads.push(primaries::head::id(h)?);
    }
    g.add_node(primaries::frame::node(ctx, &footprints, &heads)?)?;
    g.add_node(primaries::plate::node(ctx)?)?;
    Ok(())
}

/// Adds layer 3's nodes, in `names::kinds::FILL_ORDER` with each kind's keys in their lay order; returns their ids in
/// that order (the order the Pieces, the lamps' paths and the page's chunk models follow).
pub fn register_fill(g: &mut Graph, ctx: &NodeCtx, plan: &FillPlan) -> Result<Vec<NodeId>, SiteError> {
    let reads = fills::primaries(&plan.towers)?;
    let c = &plan.consts;
    let none: &[NodeId] = &[];
    let mut ids_out = Vec::new();
    let mut add = |g: &mut Graph, n: graph::Node| -> Result<(), SiteError> {
        ids_out.push(n.id().clone());
        g.add_node(n)?;
        Ok(())
    };
    for course in ids::PLAZA_COURSES {
        add(g, fills::plaza::node(ctx, course, &reads, none, c)?)?;
    }
    for &t in &plan.towers {
        add(g, fills::apron::node(ctx, ids::tower_key(t), &reads, none, c)?)?;
    }
    for part in ids::ENTRY_PARTS {
        add(g, fills::entry::node(ctx, part, &reads, none, c)?)?;
    }
    for &n in &plan.forecourts {
        add(g, fills::forecourt::node(ctx, &ids::forecourt_key(n), &reads, none, c)?)?;
    }
    for &n in &plan.exits {
        add(g, fills::exit::node(ctx, &ids::exit_key(n), &reads, none, c)?)?;
    }
    let mut walks = Vec::new();
    for &t in &plan.towers {
        add(g, fills::walk::node(ctx, ids::tower_key(t), &reads, none, c)?)?;
        walks.push(fills::walk::id(ids::tower_key(t))?);
    }
    for &t in &plan.towers {
        add(g, fills::face_kerb::node(ctx, ids::tower_key(t), &reads, none, c)?)?;
    }
    for path in ids::FOOTPATHS {
        let extra = if path == ids::YARD_PATH { walks.as_slice() } else { none };
        add(g, fills::footpath::node(ctx, path, &reads, extra, c)?)?;
    }
    for &t in &plan.courts {
        add(g, fills::entrance_court::node(ctx, ids::tower_key(t), &reads, c)?)?;
    }
    add(g, fills::yard::node(ctx, ids::MAIN, &reads, none, c)?)?;
    let yard_link = [fills::footpath::id(ids::YARD_PATH)?];
    for h in ids::HEADS {
        add(g, fills::service_head::node(ctx, h.key, &reads, &yard_link, c)?)?;
    }
    add(g, fills::frames::node(ctx, ids::MAIN, &reads, none, c)?)?;
    for o in &plan.approaches {
        add(g, fills::approach::node(ctx, o.key, &reads, &yard_link, c)?)?;
    }
    add(g, fills::lawn::node(ctx, ids::MAIN, &reads, none, c)?)?;
    Ok(ids_out)
}

/// Adds layer 4's nodes.
pub fn register_pieces(g: &mut Graph, ctx: &NodeCtx, plan: &PiecesPlan) -> Result<(), SiteError> {
    let reads = fills::primaries(&plan.towers)?;
    let c = &plan.consts;
    g.add_node(pieces::ring_furniture::node(ctx, ids::MAIN, &reads, &[], c)?)?;
    g.add_node(pieces::path_lamps::node(ctx, ids::MAIN, &reads, &plan.lamps, c)?)?;
    g.add_node(pieces::groves::node(ctx, ids::MAIN, &reads, &plan.groves, c)?)?;
    Ok(())
}

/// Adds layer 5's nodes.
pub fn register_check(g: &mut Graph, ctx: &NodeCtx, plan: &CheckPlan) -> Result<(), SiteError> {
    for c in &plan.element_checks {
        g.add_node(checks::node(ctx, &c.check, &c.element, &c.reads)?)?;
    }
    for c in &plan.main_checks {
        g.add_node(checks::main_node(ctx, &c.check, &c.reads)?)?;
    }
    Ok(())
}
