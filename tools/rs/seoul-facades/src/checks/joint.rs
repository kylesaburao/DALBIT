//! The junction seat's and the hall's checks (brief 64 items 30.1 and 34, review finding 6):
//!
//! - `towers.joint-floor`: every sample the ground level takes over the passage's walkable floor, its clear width
//!   between the jambs' inner faces from the drum seam to the hall's glass ([`JointData::passage`]), stands on a floor
//!   part's top at the street (within a walker's riser under it, as the walks read a floor: a top stepped back by the
//!   coplanar set-back is the same floor);
//! - `towers.route-exit-hall` and `towers.route-street-hall`: the ground level's primary walks (from each Stadium exit
//!   through its tower door, and from the street through the entrance's cut, to the lift hall's mouth) flood through,
//!   at their width, over the ground level's floors among its rows, its study walls and the interface band's rows
//!   ([`Route`], flooded in stage 2);
//! - `towers.walks` and `towers.guards` over the ground level (the clearance standard, README section 4): every ground
//!   walk (the street to the lift halls, each Stadium exit through the joint's passage and its tower door, the stops'
//!   lifts out to their floors, each leg stop's lift out to its terrace or the park's walk) reached at its width
//!   ([`ground_walks`]), and no edge over a drop those floods reach unguarded ([`ground_guards`]), by the ground's flood
//!   (`game::ground::check::walk`). The park's own walks and the terraces past the leg stops' thresholds aren't covered:
//!   their `checks::grid::Area` has no builder yet (`checks::walks`, `checks::guards`);
//! - `towers.service-doors`: the heads' service lift door has its two `LiftDoor` leaves and its `LiftSeam`;
//! - `towers.shaft-floors` (no lift shaft open to the void below its lowest stop): over each car's shaft at each bank's
//!   lowest stop, every sample of its plan outline (its corners and points at most [`SHAFT_STEP`] apart, b6's ruling)
//!   stands on a solid part's top no higher than the stop's floor and no more than a car slab under it: the shafts'
//!   pit (the street's, a `ShaftWall` row) or a floor already there (a study floor, such as SKY GATE's segment soffit
//!   under its legs' park stops).
//!
//! A floor, in both, is a [`Floor`]: a part a walker stands on and sees as floor ([`is_floor`]: it collides and its
//! look is opaque, not glass); a sample is closed only where a floor's top face holds it.

use ::checks::Outcome;
use geom::{Vec2, Vec3};

use crate::checks::coplanar::{GLASS_MATERIAL, Look};
use crate::checks::{check_id, element, tower_element};
use crate::game::ground::check::RISER;
use crate::game::park::lobby::names::name;
use crate::keep::Result;
use crate::lower::PartRow;
use crate::lower::section::hull;
use crate::names::{ElementId, check};
use crate::run::lifts::LiftFact;
use seoul_core::facts::tower_key::TowerKey;

/// Heights within this are one level.
const LEVEL: f64 = 1e-6;
/// A service door's leaves.
const LEAVES: usize = 2;
/// Positions within this are one bank's (a bank's stops share their wall's plan).
const SAME_BANK: f64 = 1e-3;
/// The most samples or ends a failing line names.
const LIST_MAX: usize = 4;
/// The most a shaft's samples lie apart along each side (b6's ruling on brief 64 item 30: every corner and every two
/// studs).
pub const SHAFT_STEP: f64 = 2.0;

/// A primary walk flooded in stage 2: its name, ends and width, whether it reached its end.
#[derive(Clone, Debug, PartialEq)]
pub struct Route {
    /// The walk's name (`game::ground::WALK_EXIT`, `WALK_CORE`).
    pub name: &'static str,
    /// Where it starts.
    pub from: Vec3,
    /// Where it ends.
    pub to: Vec3,
    /// Its clear width.
    pub width: f64,
    /// Whether the flood reached `to`.
    pub reached: bool,
}

/// One tower's joint and hall data for the checks.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct JointData {
    /// The passage floor's samples (plan, at the street).
    pub passage: Vec<Vec2>,
    /// The ground level's walks flooded.
    pub routes: Vec<Route>,
    /// The points at the edge of a drop the floods reached with nothing guarding them.
    pub unguarded: Vec<Vec3>,
    /// The named rows: each element, the row's name and the row.
    pub named: Vec<(ElementId, &'static str, PartRow)>,
    /// Each ground-level stop's floor key and its cars' shaft outlines (plan).
    pub shafts: Vec<(String, Vec<Vec<Vec2>>)>,
    /// How far under a stop's floor the floor closing its shafts may lie: a car slab (`LobbyValues::car_slab`).
    pub car_slab: f64,
}

/// A part with whether it is a floor ([`is_floor`]).
#[derive(Clone, Copy, Debug)]
pub struct Floor<'a> {
    /// The part.
    pub row: &'a PartRow,
    /// Whether it can close a floor.
    pub floor: bool,
}

/// A look a walker sees through: anything not wholly opaque.
const OPAQUE: f64 = 0.0;

/// Whether a part can close a floor: it collides (`collides`) and its look (`look`) is opaque and not glass.
pub fn is_floor(collides: bool, look: &Look) -> bool {
    collides && look.transparency <= OPAQUE && look.material != GLASS_MATERIAL
}

/// A part's corners.
fn corners(p: &PartRow) -> Vec<Vec3> {
    crate::game::ground::check::corners(p)
}

/// Whether `p` lies in the convex `poly` (either winding).
fn inside(poly: &[Vec2], p: Vec2) -> bool {
    let n = poly.len();
    let sides: Vec<f64> = (0..n)
        .map(|i| (poly[(i + 1) % n] - poly[i]).cross(p - poly[i]))
        .collect();
    sides.iter().all(|s| *s >= -LEVEL) || sides.iter().all(|s| *s <= LEVEL)
}

/// A part's top face's plan outline and its height.
fn top_face(p: &PartRow) -> (Vec<Vec2>, f64) {
    let pts = corners(p);
    let top = pts.iter().map(|q| q.z).fold(f64::NEG_INFINITY, f64::max);
    let face: Vec<Vec2> = pts.iter().filter(|q| top - q.z <= LEVEL).map(|q| q.plan()).collect();
    (hull(&face), top)
}

/// `towers.joint-floor` on `tower`'s `rows`.
pub fn joint_floor(tower: TowerKey, data: &JointData, rows: &[Floor<'_>]) -> Result<Outcome> {
    let floors: Vec<Vec<Vec2>> = rows
        .iter()
        .filter(|r| r.floor)
        .map(|r| top_face(r.row))
        .filter(|(face, top)| face.len() >= 3 && *top <= LEVEL && *top >= -RISER)
        .map(|(face, _)| face)
        .collect();
    let holes: Vec<Vec2> = data
        .passage
        .iter()
        .copied()
        .filter(|p| !floors.iter().any(|f| inside(f, *p)))
        .collect();
    let message = if holes.is_empty() {
        format!(
            "{} passage samples from the drum seam to the hall's floor stand on a floor at the street",
            data.passage.len()
        )
    } else {
        format!(
            "{} of {} passage samples stand on no floor at the street, the first at {:?}",
            holes.len(),
            data.passage.len(),
            &holes[..holes.len().min(LIST_MAX)]
        )
    };
    let passed = holes.is_empty() && !data.passage.is_empty();
    Ok(Outcome::new(
        check_id(check::JOINT_FLOOR)?,
        tower_element(tower)?,
        passed,
        &message,
    )?)
}

/// `check_id`'s route check over `tower`'s routes named `name`.
pub fn routes(tower: TowerKey, data: &JointData, id: &str, name: &str) -> Result<Outcome> {
    let mine: Vec<&Route> = data.routes.iter().filter(|r| r.name == name).collect();
    let failed: Vec<String> = mine
        .iter()
        .filter(|r| !r.reached)
        .map(|r| format!("{:?} to {:?} at {}", r.from, r.to, r.width))
        .collect();
    let passed = failed.is_empty() && !mine.is_empty();
    let message = if passed {
        format!("{} walks reached at their width ({})", mine.len(), mine[0].width)
    } else if mine.is_empty() {
        "no walk to flood".to_owned()
    } else {
        format!(
            "{} of {} walks not reached: {:?}",
            failed.len(),
            mine.len(),
            &failed[..failed.len().min(LIST_MAX)]
        )
    };
    Ok(Outcome::new(check_id(id)?, tower_element(tower)?, passed, &message)?)
}

/// `towers.walks` over `tower`'s ground level (module doc): every walk flooded reached at its width.
pub fn ground_walks(tower: TowerKey, data: &JointData) -> Result<Outcome> {
    let missed: Vec<String> = data
        .routes
        .iter()
        .filter(|r| !r.reached)
        .map(|r| format!("{} from {:?} to {:?} at {}", r.name, r.from, r.to, r.width))
        .collect();
    let message = format!(
        "{} ground walks, {} not reached at their widths {:?}",
        data.routes.len(),
        missed.len(),
        &missed[..missed.len().min(LIST_MAX)]
    );
    let passed = missed.is_empty() && !data.routes.is_empty();
    Ok(Outcome::new(
        check_id(check::WALKS)?,
        tower_element(tower)?,
        passed,
        &message,
    )?)
}

/// `towers.guards` over `tower`'s ground level (module doc): no edge over a drop the walks' floods reach unguarded.
pub fn ground_guards(tower: TowerKey, data: &JointData) -> Result<Outcome> {
    let message = format!(
        "{} unguarded edges over a drop the {} ground walks' floods reach, the first at {:?}",
        data.unguarded.len(),
        data.routes.len(),
        &data.unguarded[..data.unguarded.len().min(LIST_MAX)]
    );
    let passed = data.unguarded.is_empty() && !data.routes.is_empty();
    Ok(Outcome::new(
        check_id(check::GUARDS)?,
        tower_element(tower)?,
        passed,
        &message,
    )?)
}

/// `towers.service-doors`: in each element holding the heads' rows, two `LiftDoor` leaves and a `LiftSeam`.
pub fn service_doors(data: &JointData, heads: &ElementId) -> Result<Outcome> {
    let count = |n: &str| data.named.iter().filter(|(id, k, _)| id == heads && *k == n).count();
    let (leaves, seams) = (count(name::DOOR), count(name::SEAM));
    let passed = leaves == LEAVES && seams == 1;
    let message = format!("the service lift door: {leaves} LiftDoor leaves and {seams} LiftSeam");
    Ok(Outcome::new(
        check_id(check::SERVICE_DOORS)?,
        element(heads)?,
        passed,
        &message,
    )?)
}

/// The samples over a shaft's plan outline `o` (its first side from point 0 to 1, its second from 0 to 3): its corners
/// and points at most [`SHAFT_STEP`] apart along each side.
fn shaft_samples(o: &[Vec2]) -> Vec<Vec2> {
    let [a, b, d] = [o[0], o[1], o[3]];
    let steps = |l: f64| {
        // A side's length over the step, rounded up: small and non-negative.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        let n = (l / SHAFT_STEP).ceil().max(1.0) as u32;
        n
    };
    let (n1, n2) = (steps((b - a).length()), steps((d - a).length()));
    (0..=n1)
        .flat_map(|i| {
            (0..=n2)
                .map(move |j| a + (b - a) * (f64::from(i) / f64::from(n1)) + (d - a) * (f64::from(j) / f64::from(n2)))
        })
        .collect()
}

/// What `towers.shaft-floors` says of a tower with no lift rows (GUST, whose way up is the house's lifts): no shaft to
/// floor.
const NO_BANK: &str = "no lift bank: no shaft to floor";

/// `towers.shaft-floors` on `tower`'s stops `lifts` over its `rows` (module doc): each bank's lowest stop (its stops
/// share the wall's plan) has every sample of each car's shaft standing on a floor's top at most a car slab under its
/// floor; a tower with no stops passes ([`NO_BANK`]).
pub fn shaft_floors(tower: TowerKey, data: &JointData, lifts: &[LiftFact], rows: &[Floor<'_>]) -> Result<Outcome> {
    let tops: Vec<(Vec<Vec2>, f64)> = rows
        .iter()
        .filter(|r| r.floor)
        .map(|r| top_face(r.row))
        .filter(|(face, _)| face.len() >= 3)
        .collect();
    let same = |a: &LiftFact, b: &LiftFact| {
        a.wall == b.wall
            && (a.face_x - b.face_x).abs() <= SAME_BANK
            && (a.door1_y - b.door1_y).abs() <= SAME_BANK
            && a.turn == b.turn
            && a.pivot == b.pivot
    };
    let lowest: Vec<&LiftFact> = lifts
        .iter()
        .filter(|l| !lifts.iter().any(|o| same(l, o) && o.z < l.z - LEVEL))
        .collect();
    let mut bare = Vec::new();
    for l in &lowest {
        let Some((_, shafts)) = data.shafts.iter().find(|(floor, _)| *floor == l.floor) else {
            bare.push(format!("{} at {}: no shaft outlines", l.floor, l.z));
            continue;
        };
        let closed = |p: &Vec2| {
            tops.iter()
                .any(|(face, top)| *top <= l.z + LEVEL && *top >= l.z - data.car_slab - LEVEL && inside(face, *p))
        };
        let samples: Vec<Vec2> = shafts
            .iter()
            .filter(|o| o.len() == 4)
            .flat_map(|o| shaft_samples(o))
            .collect();
        let open: Vec<&Vec2> = samples.iter().filter(|p| !closed(p)).collect();
        if samples.is_empty() || !open.is_empty() {
            bare.push(format!(
                "{} at {}: {} of {} shaft samples open, the first at {:?}",
                l.floor,
                l.z,
                open.len(),
                samples.len(),
                &open[..open.len().min(LIST_MAX)]
            ));
        }
    }
    let passed = bare.is_empty();
    let message = if lowest.is_empty() {
        NO_BANK.to_owned()
    } else if bare.is_empty() {
        format!(
            "{} banks' lowest stops: every shaft sample closed by a floor within a car slab under the stop",
            lowest.len()
        )
    } else {
        format!("lowest stops with a shaft open below: {bare:?}")
    };
    Ok(Outcome::new(
        check_id(check::SHAFT_FLOORS)?,
        tower_element(tower)?,
        passed,
        &message,
    )?)
}
