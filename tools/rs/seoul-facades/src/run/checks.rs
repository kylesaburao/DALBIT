//! The Towers checks over the run (the plan's section 9; C1's [`crate::checks`]), on every tower's stage 2 built in
//! this run, never the cache: a cached tower holds its written rows, not its parts or its map report.
//!
//! - `towers.study-map`: each tower's stage 1 and its map report;
//! - `towers.coplanar`: every tower's parts together, at `Kit.Detail.COPLANAR_TOL`;
//! - `towers.junction-roofed`: GUST's parts over its junction storey, the footprint the study's warm junction prism
//!   (`game::ground::check::is_junction_glow`) stands on, placed;
//! - `towers.clear-stadium-envelope`: the keep-outs reserved from the committed peer pages (`studio/context`), the
//!   drum's outer line and the junction storey ([`crate::keep::reserve`]); no roof seat element and no rig envelope is
//!   an input ([`PARTIAL`]);
//! - `towers.lift-paths`: each lift stop stage 2 builds (the park's `SkyFloor`) against the model paths the pages
//!   write.
//!
//! The checks no run input feeds are listed in [`NOT_RUN`], each with what it lacks.

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use ::checks::Outcome;
use geom::Vec2;
use kit::Kit;
use seoul_core::ElementRows;
use seoul_core::consts::RoofDims;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use seoul_core::rows::Ref;
use seoul_towers::drum_line::outer_line;

use crate::checks::envelope::{RoofSeat, clear_stadium_envelope};
use crate::checks::lift_paths::{LiftStop, lift_paths};
use crate::checks::{Rows, Values, coplanar::coplanar, junction::junction_roofed, study_map::study_map};
use crate::game::elements::models::{PATH_ROOT, PATH_SEP};
use crate::game::elements::{Floor, lift_path};
use crate::game::ground::check::is_junction_glow;
use crate::keep::{Inputs, JUNCTION_FLOOR, JUNCTION_TOP, Junction, PeerPages, reserve};
use crate::lower::{MapReport, PartRow, Placement};
use crate::names::{ElementId, check};
use crate::run::error::{Result, RunError};
use crate::study::{Prim, Tower};

/// The folder of the committed peer pages the keep-outs are reserved from.
pub const PEER_PAGES: &str = "studio/context";

/// The blocking checks this run doesn't feed, each with what it lacks.
pub const NOT_RUN: [(&str, &str); 3] = [
    (
        check::WALKS,
        "no walk Area (checks::grid::Area) is built from the run's rows",
    ),
    (
        check::GUARDS,
        "no walk Area (checks::grid::Area) is built from the run's rows",
    ),
    (
        check::INTERFACE_PARITY,
        "no check function: G2's tests/interface_parity.rs holds it",
    ),
];

/// The inputs `towers.clear-stadium-envelope` runs without.
pub const PARTIAL: [(&str, &str); 1] = [(
    check::CLEAR_STADIUM_ENVELOPE,
    "no rig envelope (seoul_production.rig_envelopes) and no roof seat element is an input; the drum, the roof, the \
     rings, the fixtures and the junction storey are",
)];

/// One tower's stage 2 as the checks read it.
pub struct TowerCheck<'a> {
    /// The tower.
    pub tower: TowerKey,
    /// Its stage 1.
    pub t: &'a Tower,
    /// Its placement.
    pub place: Placement,
    /// Each element's parts.
    pub rows: Vec<(ElementId, Vec<PartRow>)>,
    /// The lowering's map report.
    pub report: MapReport,
    /// The lift stops stage 2 built.
    pub stops: Vec<Floor>,
}

/// Every outcome of the checks the run feeds (module doc), over `towers` and the written `elements`.
pub fn outcomes(repo: &Path, kit: &Kit, towers: &[TowerCheck<'_>], elements: &[ElementRows]) -> Result<Vec<Outcome>> {
    let values = Values::load(kit)?;
    let owned: Vec<(ElementId, &[PartRow])> = towers
        .iter()
        .flat_map(|t| t.rows.iter().map(|(id, parts)| (*id, parts.as_slice())))
        .collect();
    let rows: &Rows<'_> = &owned;
    let mut out = Vec::new();
    for t in towers {
        out.push(study_map(t.t, &t.t.prims, &t.report)?);
    }
    out.extend(coplanar(rows, values.coplanar_tol)?);
    let junction = junction(towers)?;
    if let Some(j) = &junction {
        out.push(junction_roofed(j, TowerKey::Gust, rows, values.joint_tol)?);
    }
    let peers = PeerPages::read(&repo.join(PEER_PAGES))?;
    let drum = outer_line(&Frames::load(repo)?);
    let keep = reserve(
        &peers,
        &Inputs {
            drum: &drum,
            junction: junction.as_ref(),
            ..Inputs::default()
        },
    )?;
    let none = BTreeSet::new();
    let seat = RoofSeat {
        elements: &none,
        band_top: RoofDims::STREET_Z,
    };
    out.extend(clear_stadium_envelope(rows, &keep, seat, values.coplanar_set)?);
    let paths: Vec<(TowerKey, Floor, String)> = towers
        .iter()
        .flat_map(|t| t.stops.iter().map(|f| (t.tower, *f, lift_path(t.tower, *f))))
        .collect();
    let stops: Vec<LiftStop<'_>> = paths
        .iter()
        .map(|(tower, floor, path)| LiftStop {
            tower: *tower,
            stop: floor.as_str(),
            path,
        })
        .collect();
    out.extend(lift_paths(&stops, &model_paths(elements)?)?);
    Ok(out)
}

/// GUST's junction storey: the placed footprint of its warm junction prism, counter-clockwise in plan, from
/// [`JUNCTION_FLOOR`] to [`JUNCTION_TOP`]; `None` when GUST isn't among `towers`.
fn junction(towers: &[TowerCheck<'_>]) -> Result<Option<Junction>> {
    let Some(gust) = towers.iter().find(|t| t.tower == TowerKey::Gust) else {
        return Ok(None);
    };
    let pb = gust
        .t
        .prims
        .iter()
        .find_map(|p| match p {
            Prim::Prism { pb, .. } if is_junction_glow(p) => Some(pb),
            _ => None,
        })
        .ok_or_else(|| RunError::Value("GUST has no junction prism".to_owned()))?;
    let mut outline: Vec<Vec2> = pb
        .iter()
        .map(|q| {
            let p = gust.place.point([q[0], JUNCTION_FLOOR, q[1]]);
            Vec2::new(p.x, p.y)
        })
        .collect();
    if signed_area(&outline) < 0.0 {
        outline.reverse();
    }
    Ok(Some(Junction {
        outline,
        z0: JUNCTION_FLOOR,
        z1: JUNCTION_TOP,
    }))
}

/// Twice a polygon's signed area: positive counter-clockwise.
fn signed_area(p: &[Vec2]) -> f64 {
    (0..p.len())
        .map(|i| {
            let (a, b) = (p[i], p[(i + 1) % p.len()]);
            a.x * b.y - b.x * a.y
        })
        .sum()
}

/// The full path of every Models row the elements write (`Workspace.DalbitSeoul.Towers.<Model>...`), each row's
/// parent resolved through its own element's rows or another's.
fn model_paths(elements: &[ElementRows]) -> Result<BTreeSet<String>> {
    let by_id: BTreeMap<String, &ElementRows> = elements.iter().map(|e| (e.id.to_string(), e)).collect();
    let mut out = BTreeSet::new();
    for e in elements {
        for i in 0..e.models.len() {
            out.insert(path_of(&by_id, e, i, elements.len())?);
        }
    }
    Ok(out)
}

/// The path of Models row `i` of `e`, following at most `depth` parents.
fn path_of(by_id: &BTreeMap<String, &ElementRows>, e: &ElementRows, i: usize, depth: usize) -> Result<String> {
    let model = e
        .models
        .get(i)
        .ok_or_else(|| RunError::Value(format!("{}: no Models row {}", e.id, i + 1)))?;
    if depth == 0 {
        return Err(RunError::Value(format!("{}: a Models parent cycle", e.id)));
    }
    let parent = match &model.parent {
        Ref::None => PATH_ROOT.to_owned(),
        Ref::Local(at) => path_of(by_id, e, row(*at)?, depth - 1)?,
        Ref::Foreign(id, at) => {
            let other = by_id
                .get(&id.to_string())
                .ok_or_else(|| RunError::Value(format!("{}: a parent in {id}, which no element is", e.id)))?;
            path_of(by_id, other, row(*at)?, depth - 1)?
        }
    };
    Ok(format!("{parent}{PATH_SEP}{}", model.name))
}

/// A reference's row index, from 0.
fn row(at: u32) -> Result<usize> {
    usize::try_from(at)
        .ok()
        .and_then(|i| i.checked_sub(1))
        .ok_or_else(|| RunError::Value(format!("Models reference {at}")))
}
