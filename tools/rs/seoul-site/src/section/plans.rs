//! Each layer's register plan, read off the repo or the layers before: the inputs' page and archive items (layer 1)
//! with the Towers' forms (Stage A's footprints), the footprints' items (layer 2, by stage), the fills' keys from the Site's view (layer 3: the
//! forecourt strips the frame gives, the archive's exits, the openings with a door onto the site and no head), and the
//! pieces' reads (layer 4: the fills that laid paths, in `register_fill`'s order, then every keep-out tile).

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
use crate::inputs::towers_facts::{self, DoorKind, TowersFacts};
use crate::names::ids::{self, OPENINGS};
use crate::pieces;
use crate::primaries::footprint::FootprintSource;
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

/// Layer 2's plan for footprints from `footprints`: the frames' datum items, then Stage A's each tower's archive loft and
/// raft and Kit's `SEAM_W`, or Stage B's Towers facts.
pub fn primary(towers: &[TowerKey], footprints: FootprintSource) -> Result<PrimaryPlan, SiteError> {
    let mut consts: Vec<SourceId> = frames_inputs()?
        .into_iter()
        .filter_map(|i| match i {
            graph::InputId::Source(s) => Some(s),
            graph::InputId::Node(_) => None,
        })
        .collect();
    match footprints {
        FootprintSource::Towers => {
            for &t in towers {
                consts.push(archive_object(row(t).mass)?);
                consts.push(archive_object(foundation_id(t))?);
            }
            consts.push(kit_path(&SEAM_W_PATH)?);
        }
        FootprintSource::Facades => consts.push(towers_facts::source_id()?),
    }
    Ok(PrimaryPlan {
        towers: towers.to_vec(),
        footprints,
        consts,
    })
}

/// Layer 3's plan from the Site's view; its `consts` are the Kit values the fills read (`COPLANAR_SET`, `JOINT_TOL`,
/// `BRASS_LINE`, Plan's `DOOR_H`). `facts`, the Towers' facts in Stage B (`None` in Stage A), give the towers with a
/// street door an entrance court.
pub fn fill(view: &SiteView, towers: &[TowerKey], facts: Option<&TowersFacts>) -> Result<FillPlan, SiteError> {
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
    let mut courts = Vec::new();
    if let Some(facts) = facts {
        for &t in towers {
            if facts.tower(t)?.doors_of(DoorKind::Street).next().is_some() {
                courts.push(t);
            }
        }
    }
    let approaches = OPENINGS
        .into_iter()
        .filter(|o| view.doors.iter().any(|(_, name, _)| *name == o.name))
        .collect();
    Ok(FillPlan {
        towers: towers.to_vec(),
        forecourts,
        exits,
        courts,
        approaches,
        consts: vec![
            kit_path(&COPLANAR_SET_PATH)?,
            kit_path(&JOINT_TOL_PATH)?,
            kit_path(&BRASS_LINE_PATH)?,
            kit_path(&[PLAN_TABLE, DOOR_H])?,
        ],
    })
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
