//! The Towers checks over the run (the plan's section 9; C1's [`crate::checks`]), on every tower's stage 2 built in
//! this run, never the cache: a cached tower holds its written rows, not its parts or its map report.
//!
//! - `towers.study-map`: each tower's stage 1 and its map report;
//! - `towers.coplanar`: every tower's parts together, at `Kit.Detail.COPLANAR_TOL`, counting pairs of differing looks
//!   ([`COUNT_TEXTURED_SAME_FINISH`]);
//! - `towers.junction-roofed`: GUST's parts over its junction storey, the footprint the study's warm junction prism
//!   (`game::ground::check::is_junction_glow`) stands on, placed;
//! - `towers.clear-stadium-envelope`: the keep-outs reserved from the committed peer pages (`studio/context`), the
//!   drum's outer line, the junction storey and every tower's interface band (G2's solids) ([`crate::keep::reserve`]);
//!   the roof seat is the band's elements of [`ROOF_SEAT`], its top the highest of their rows ([`PARTIAL`]);
//! - `towers.lift-paths`: every `Lifts` row's path (the ground level's stops and the park's `SkyFloor`) against the
//!   model paths the pages write.
//!
//! - `towers.ground-intrusion`: the ground level's rows that enter a study solid (G3's intrusion test), one line per
//!   ground element and study element.
//! - `towers.joint-floor`, `towers.route-exit-hall`, `towers.route-street-hall`, `towers.service-doors` and
//!   `towers.shaft-floors`: the junction seat's and the hall's ([`crate::checks::joint`]), per tower.
//!
//! The checks no run input feeds are listed in [`NOT_RUN`], each with what it lacks.

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use ::checks::Outcome;
use geom::{Solid, Vec2};
use kit::Kit;
use seoul_core::ElementRows;
use seoul_core::consts::RoofDims;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::frames::Frames;
use seoul_core::rows::Ref;
use seoul_towers::drum_line::outer_line;

use crate::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar};
use crate::checks::envelope::{RoofSeat, clear_stadium_envelope};
use crate::checks::joint::{self, JointData};
use crate::checks::lift_paths::{LiftStop, lift_paths};
use crate::checks::{
    Rows, Values, check_id, element, junction::junction_roofed, row_solid, study_map::study_map, tower_element,
};
use crate::game::elements::models::{PATH_ROOT, PATH_SEP};
use crate::game::ground::{WALK_CORE, WALK_EXIT, heads_element};

use crate::game::ground::check::is_junction_glow;
use crate::ground::interface::Class;
use crate::keep::stadium::JointSpan;
use crate::keep::{Inputs, JUNCTION_FLOOR, JUNCTION_TOP, Junction, KeepError, PeerPages, reserve};
use crate::lower::{MapReport, PartRow, Placement};
use crate::names::{ElementId, check};
use crate::run::error::{Result, RunError};
use crate::run::lifts::LiftFact;
use crate::run::tower::Intrusion;
use crate::study::site::SiteData;
use crate::study::{Prim, Tower};

/// The halving divisor.
const HALF: f64 = 2.0;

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

/// The inputs `towers.clear-stadium-envelope` runs without or stands in for.
pub const PARTIAL: [(&str, &str); 1] = [(
    check::CLEAR_STADIUM_ENVELOPE,
    "no rig envelope or housed range is a keep-out input (the rings and fixtures are), and the roof seat's band top is \
     the highest roof seat row's top, not the roof's seat deck line (seoul_roof_geom.Seat.deck_z)",
)];

/// The joint spans (b6's ruling on brief 64 item 30.1): each tower's joint block (the spec's `STADIUM.joints`, b5's
/// joint blocks) bounds the span's bearings about the drum's centre (`STADIUM.root`) where its two sides cross the drum
/// seam (the glazed closure's outer face, `STADIUM.closure`), each side running from a drum-side corner to the tower
/// corner beside it; its wall from the street to the span's head (`STADIUM.jointHead`, b5's `JOINT_HEAD`) is that
/// face, as the spec's own stadium draws it.
pub fn joint_spans(data: &SiteData) -> Result<Vec<JointSpan>> {
    let g = &data.stadium;
    let root = Vec2::new(g.root[0], g.root[1]);
    let seam = g.closure.r + g.closure.t / HALF;
    let mut out = Vec::new();
    for corners in g.joints.values() {
        let pts: Vec<Vec2> = corners.iter().map(|c| Vec2::new(c[0], c[1])).collect();
        let n = pts.len();
        let dist = |p: Vec2| (p - root).length();
        let mut order: Vec<usize> = (0..n).collect();
        order.sort_by(|a, b| dist(pts[*a]).total_cmp(&dist(pts[*b])));
        // Each drum-side corner's side: toward its farther neighbour, crossed with the seam.
        let crossing = |i: usize| {
            let (prev, next) = (pts[(i + n - 1) % n], pts[(i + 1) % n]);
            let far = if dist(prev) > dist(next) { prev } else { next };
            let (c, e) = (pts[i], far - pts[i]);
            let (o, aa) = (c - root, e.dot(e));
            let bb = 2.0 * o.dot(e);
            let cc = o.dot(o) - seam * seam;
            let t = (-bb + (bb * bb - 4.0 * aa * cc).max(0.0).sqrt()) / (2.0 * aa);
            let p = c + e * t;
            (p.y - root.y).atan2(p.x - root.x)
        };
        let [a, b] = [order.first(), order.get(1)].map(|i| i.map(|i| crossing(*i)));
        let (Some(a), Some(b)) = (a, b) else {
            return Err(RunError::Value("a joint block with under two corners".to_owned()));
        };
        let ccw = (b - a).rem_euclid(std::f64::consts::TAU) < std::f64::consts::PI;
        let (from, to) = if ccw { (a, b) } else { (b, a) };
        out.push(JointSpan {
            root,
            from,
            to,
            seam,
            head: g.joint_head,
        });
    }
    Ok(out)
}

/// The interface band's classes b3's exemption names as the roof seat (`seoul_towers_stadium_checks.ROOF_SEAT_CLASSES`:
/// the bearer, its beam and the shoes), with the stone the roof lands on.
pub const ROOF_SEAT: [Class; 4] = [Class::Shoe, Class::Bearer, Class::BearerBeam, Class::RoofSeat];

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
    /// Its lift stops' `Lifts` rows.
    pub lifts: Vec<LiftFact>,
    /// The ground level's rows that enter a study solid.
    pub intrusions: Vec<Intrusion>,
    /// The junction seat's and the hall's check data.
    pub joint: JointData,
}

/// Every outcome of the checks the run feeds (module doc), over `towers` and the written `elements`.
pub fn outcomes(
    repo: &Path,
    kit: &Kit,
    towers: &[TowerCheck<'_>],
    band: &[Solid],
    elements: &[ElementRows],
) -> Result<Vec<Outcome>> {
    let values = Values::load(kit)?;
    let owned: Vec<(ElementId, &[PartRow])> = towers
        .iter()
        .flat_map(|t| t.rows.iter().map(|(id, parts)| (*id, parts.as_slice())))
        .collect();
    let rows: &Rows<'_> = &owned;
    let mut out = Vec::new();
    for t in towers {
        out.push(study_map(t.t, &t.t.prims, &t.report)?);
        let mine: Vec<&PartRow> = t.rows.iter().flat_map(|(_, rows)| rows.iter()).collect();
        out.push(joint::joint_floor(t.tower, &t.joint, &mine)?);
        out.push(joint::routes(t.tower, &t.joint, check::ROUTE_EXIT_HALL, WALK_EXIT)?);
        out.push(joint::routes(t.tower, &t.joint, check::ROUTE_STREET_HALL, WALK_CORE)?);
        let heads = heads_element(t.tower);
        out.push(joint::service_doors(&t.joint, &heads)?);
        out.push(joint::shaft_floors(t.tower, &t.joint, &t.lifts)?);
    }
    let looks = Looks::load(repo, kit)?;
    let look = |key: &FinishKey| looks.look(key);
    out.extend(coplanar(rows, values.coplanar_tol, &look, COUNT_TEXTURED_SAME_FINISH)?);
    let junction = junction(towers)?;
    if let Some(j) = &junction {
        out.push(junction_roofed(j, TowerKey::Gust, rows, values.joint_tol)?);
    }
    let peers = PeerPages::read(&repo.join(PEER_PAGES))?;
    let drum = outer_line(&Frames::load(repo)?);
    let spans = joint_spans(&SiteData::load()?)?;
    let keep = reserve(
        &peers,
        &Inputs {
            drum: &drum,
            junction: junction.as_ref(),
            interface_band: band,
            spans: &spans,
            ..Inputs::default()
        },
    )?;
    let (seat_elements, band_top) = roof_seat(towers)?;
    let seat = RoofSeat {
        elements: &seat_elements,
        band_top,
    };
    out.extend(clear_stadium_envelope(rows, &keep, seat, values.coplanar_set)?);
    let stops: Vec<LiftStop<'_>> = towers
        .iter()
        .flat_map(|t| {
            t.lifts.iter().map(|l| LiftStop {
                tower: t.tower,
                stop: &l.floor,
                path: &l.path,
            })
        })
        .collect();
    out.extend(lift_paths(&stops, &model_paths(elements)?)?);
    out.extend(ground_intrusions(towers)?);
    Ok(out)
}

/// `towers.ground-intrusion`: one line per ground element and study element a row of the one enters the other by (its
/// rows and the deepest), and a passing line per tower with none, so an accepted pair is named exactly.
fn ground_intrusions(towers: &[TowerCheck<'_>]) -> Result<Vec<Outcome>> {
    let id = check_id(check::GROUND_INTRUSION)?;
    let mut out = Vec::new();
    for t in towers {
        let mut pairs: BTreeMap<(ElementId, ElementId), (usize, f64)> = BTreeMap::new();
        for i in &t.intrusions {
            let e = pairs.entry((i.element, i.study_element)).or_insert((0, 0.0));
            e.0 += 1;
            e.1 = e.1.max(i.depth);
        }
        if pairs.is_empty() {
            let message = "no ground-level row enters a study solid";
            out.push(Outcome::new(id.clone(), tower_element(t.tower)?, true, message)?);
        }
        for ((row, study), (count, depth)) in pairs {
            let message = format!("{count} rows enter the study piece, the deepest by {depth:.3}");
            out.push(Outcome::between(
                id.clone(),
                element(&row)?,
                element(&study)?,
                false,
                &message,
            )?);
        }
    }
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

/// The roof seat's elements (every tower's [`ROOF_SEAT`] elements with rows) and its band's top: the highest top of
/// their rows, or the street with none.
fn roof_seat(towers: &[TowerCheck<'_>]) -> Result<(BTreeSet<ElementId>, f64)> {
    let mut elements = BTreeSet::new();
    let mut top = RoofDims::STREET_Z;
    for t in towers {
        let seats: Vec<ElementId> = ROOF_SEAT.iter().map(|c| c.element(t.tower)).collect();
        for (id, rows) in t.rows.iter().filter(|(id, _)| seats.contains(id)) {
            elements.insert(*id);
            for r in rows {
                top = top.max(row_solid(r)?.aabb().map_err(KeepError::from)?.max().z);
            }
        }
    }
    Ok((elements, top))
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
