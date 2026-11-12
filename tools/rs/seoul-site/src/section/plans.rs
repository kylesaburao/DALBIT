//! Each layer's register plan, read off the repo or the layers before: the inputs' page and archive items (layer 1)
//! with the Towers' forms, the footprints' items (layer 2), the fills' keys from the Site's view (layer 3: the
//! forecourt strips the frame gives, the archive's exits, the openings with a door onto the site and no head), and the
//! pieces' reads (layer 4: the fills that laid paths, in lay order, then every keep-out tile). [`fill_ids`] is
//! `register_fill`'s order, `FILL_ORDER` with each kind's keys in their lay order: the Pieces, the lamps' paths, the
//! chunk models and the section's hidden pass all follow it.

use graph::{Graph, NodeId, SourceId};
use keepout::KeepOut;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH, SEAM_W_PATH};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::{archive_object, frames_inputs, kit_path};
use seoul_towers::nodes::{add_sources, form_node};
use seoul_towers::towers::row;

use crate::consts::base::kit_reads::{BRASS_LINE_PATH, DOOR_H};
use crate::consts::landscape::PLAN_TABLE;
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills;
use crate::names::ids::{self, OPENINGS};
use crate::pieces;
use crate::primaries::footprint::raft::foundation_id;
use crate::primaries::view::SiteView;
use crate::register::{FillPlan, InterfacePlan, PiecesPlan, PrimaryPlan};
use crate::section::RepoInputs;
use crate::{ElementOut, inputs};

/// A towers failure as the crate's error.
fn towers_error(e: impl std::fmt::Display) -> SiteError {
    SiteError::Name(e.to_string())
}

/// Layer 1's plan; the archive's items are added to `g` as they are made (`inputs::archive::sources`).
pub fn interface(g: &mut Graph, repo: &RepoInputs) -> Result<InterfacePlan, SiteError> {
    let mut archive = Vec::new();
    for (id, fp, value) in inputs::archive::sources(&repo.archive, &repo.datum)? {
        archive.push(id.clone());
        g.add_source(id, fp, value)?;
    }
    Ok(InterfacePlan {
        district: vec![ids::page_source(ids::PAGE_DISTRICT)?],
        district_block: vec![ids::page_source(ids::PAGE_SITE)?],
        openings: vec![ids::page_source(ids::PAGE_BELOW)?],
        archive,
    })
}

/// The Towers' form nodes and their sources (`seoul.towers.form.<T>`, which the footprints read).
pub fn tower_forms(g: &mut Graph, repo: &RepoInputs) -> Result<(), SiteError> {
    add_sources(g, &repo.towers).map_err(towers_error)?;
    for t in TowerKey::ALL {
        g.add_node(form_node(t).map_err(towers_error)?)?;
    }
    Ok(())
}

/// Layer 2's plan: the frames' datum items, each tower's archive loft and raft, Kit's `SEAM_W`.
pub fn primary(towers: &[TowerKey]) -> Result<PrimaryPlan, SiteError> {
    let mut consts: Vec<SourceId> = frames_inputs()?
        .into_iter()
        .filter_map(|i| match i {
            graph::InputId::Source(s) => Some(s),
            graph::InputId::Node(_) => None,
        })
        .collect();
    for &t in towers {
        consts.push(archive_object(row(t).mass)?);
        consts.push(archive_object(foundation_id(t))?);
    }
    consts.push(kit_path(&SEAM_W_PATH)?);
    Ok(PrimaryPlan {
        towers: towers.to_vec(),
        consts,
    })
}

/// Layer 3's plan from the Site's view; its `consts` are the Kit values the fills read (`COPLANAR_SET`, `JOINT_TOL`,
/// `BRASS_LINE`, Plan's `DOOR_H`).
pub fn fill(view: &SiteView, towers: &[TowerKey]) -> Result<FillPlan, SiteError> {
    let forecourts = ids::FORECOURTS
        .into_iter()
        .zip(&view.facts.frame.forecourt)
        .filter(|(_, r)| r.is_some())
        .map(|(n, _)| n)
        .collect();
    let exits = view
        .facts
        .archive
        .exits
        .iter()
        .map(|e| {
            e.route_id
                .rsplit('.')
                .next()
                .and_then(|n| n.parse::<u32>().ok())
                .ok_or_else(|| SiteError::Name(format!("exit route {} has no serial", e.route_id)))
        })
        .collect::<Result<Vec<_>, _>>()?;
    let approaches = OPENINGS
        .into_iter()
        .filter(|o| view.doors.iter().any(|(_, name, _)| *name == o.name))
        .collect();
    Ok(FillPlan {
        towers: towers.to_vec(),
        forecourts,
        exits,
        approaches,
        consts: vec![
            kit_path(&COPLANAR_SET_PATH)?,
            kit_path(&JOINT_TOL_PATH)?,
            kit_path(&BRASS_LINE_PATH)?,
            kit_path(&[PLAN_TABLE, DOOR_H])?,
        ],
    })
}

/// The fills' ids in `register_fill`'s order (module doc).
pub fn fill_ids(plan: &FillPlan) -> Result<Vec<NodeId>, SiteError> {
    let mut out = Vec::new();
    for course in ids::PLAZA_COURSES {
        out.push(fills::plaza::id(course)?);
    }
    for part in ids::ENTRY_PARTS {
        out.push(fills::entry::id(part)?);
    }
    for &n in &plan.forecourts {
        out.push(fills::forecourt::id(&ids::forecourt_key(n))?);
    }
    for &n in &plan.exits {
        out.push(fills::exit::id(&ids::exit_key(n))?);
    }
    for &t in &plan.towers {
        out.push(fills::walk::id(ids::tower_key(t))?);
    }
    for &t in &plan.towers {
        out.push(fills::face_kerb::id(ids::tower_key(t))?);
    }
    for path in ids::FOOTPATHS {
        out.push(fills::footpath::id(path)?);
    }
    out.push(fills::yard::id(ids::MAIN)?);
    for h in ids::HEADS {
        out.push(fills::service_head::id(h.key)?);
    }
    out.push(fills::frames::id(ids::MAIN)?);
    for o in &plan.approaches {
        out.push(fills::approach::id(o.key)?);
    }
    out.push(fills::lawn::id(ids::MAIN)?);
    Ok(out)
}

/// The pieces' ids in `register_pieces`' order.
pub fn piece_ids() -> Result<Vec<NodeId>, SiteError> {
    Ok(vec![
        pieces::ring_furniture::id(ids::MAIN)?,
        pieces::path_lamps::id(ids::MAIN)?,
        pieces::groves::id(ids::MAIN)?,
    ])
}

/// Each fill's keep-outs, in order.
#[must_use]
pub fn keep_outs(fills: &[(NodeId, ElementOut<FillFacts>)]) -> Vec<(NodeId, Vec<KeepOut>)> {
    fills
        .iter()
        .map(|(id, out)| (id.clone(), out.keep_outs.clone()))
        .collect()
}

/// Layer 4's plan: the lamps read the fills that laid paths (in order) and every tile; the groves every tile; both
/// Kit's `COPLANAR_SET`.
pub fn pieces(
    towers: &[TowerKey],
    fills: &[(NodeId, ElementOut<FillFacts>)],
    tiles: &[NodeId],
) -> Result<PiecesPlan, SiteError> {
    let mut lamps: Vec<NodeId> = fills
        .iter()
        .filter(|(_, out)| !out.facts.paths.is_empty())
        .map(|(id, _)| id.clone())
        .collect();
    lamps.extend_from_slice(tiles);
    Ok(PiecesPlan {
        towers: towers.to_vec(),
        lamps,
        groves: tiles.to_vec(),
        consts: vec![kit_path(&COPLANAR_SET_PATH)?],
    })
}
