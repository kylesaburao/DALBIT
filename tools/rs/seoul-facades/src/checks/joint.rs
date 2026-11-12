//! The junction seat's and the hall's checks (brief 64 items 30.1 and 34, review finding 6):
//!
//! - `towers.joint-floor`: every sample the ground level takes over the passage's floor, from the drum seam to the
//!   hall's floor ([`JointData::passage`]), stands on a part's top at the street (within a walker's riser under it, as
//!   the walks read a floor: a top stepped back by the coplanar set-back is the same floor);
//! - `towers.route-exit-hall` and `towers.route-street-hall`: the ground level's primary walks (from each Stadium exit
//!   through its tower door, and from the street through the entrance's cut, to the lift hall's mouth) flood through,
//!   at their width, over the ground level's floors among its rows, its study walls and the interface band's rows
//!   ([`Route`], flooded in stage 2);
//! - `towers.service-doors`: the heads' service lift door has its two `LiftDoor` leaves and its `LiftSeam`;
//! - `towers.shaft-floors`: each lift bank's lowest stop has a pit floor: a `ShaftWall` part whose top is at or under
//!   the stop's floor covers every car's middle.

use ::checks::Outcome;
use geom::{Vec2, Vec3};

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
/// The halving divisor.
const HALF: f64 = 2.0;
/// Positions within this are one bank's (a bank's stops share their wall's plan).
const SAME_BANK: f64 = 1e-3;
/// The most samples or ends a failing line names.
const LIST_MAX: usize = 4;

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
    /// The primary walks flooded.
    pub routes: Vec<Route>,
    /// The named rows: each element, the row's name and the row.
    pub named: Vec<(ElementId, &'static str, PartRow)>,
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
pub fn joint_floor(tower: TowerKey, data: &JointData, rows: &[&PartRow]) -> Result<Outcome> {
    let floors: Vec<Vec<Vec2>> = rows
        .iter()
        .map(|r| top_face(r))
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

/// A stop's car middles in plan: each door's middle, half the shaft's depth behind the lift wall's hall face, turned
/// about the lobby's pivot.
fn cars(l: &LiftFact) -> Vec<Vec2> {
    let (c, s) = l
        .turn
        .map_or((1.0, 0.0), |t| (t.to_radians().cos(), t.to_radians().sin()));
    let pivot = l.pivot.map_or(Vec2::ZERO, |p| Vec2::new(p[0], p[1]));
    (0..l.doors)
        .map(|k| {
            let local = Vec2::new(l.face_x - l.inward * l.depth / HALF, l.door1_y + f64::from(k) * l.pitch);
            let d = local - pivot;
            pivot + Vec2::new(d.x * c - d.y * s, d.x * s + d.y * c)
        })
        .collect()
}

/// `towers.shaft-floors` on `tower`'s stops `lifts`: each bank's lowest stop (its stops share the wall's plan) has a
/// `ShaftWall` part at or under its floor covering every car's middle.
pub fn shaft_floors(tower: TowerKey, data: &JointData, lifts: &[LiftFact]) -> Result<Outcome> {
    let pits: Vec<(Vec<Vec2>, f64)> = data
        .named
        .iter()
        .filter(|(_, k, _)| *k == name::SHAFT)
        .map(|(_, _, r)| top_face(r))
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
    let bare: Vec<String> = lowest
        .iter()
        .filter(|l| {
            !cars(l)
                .iter()
                .all(|c| pits.iter().any(|(face, top)| *top <= l.z + LEVEL && inside(face, *c)))
        })
        .map(|l| format!("{} at {}", l.floor, l.z))
        .collect();
    let passed = bare.is_empty() && !lowest.is_empty();
    let message = if bare.is_empty() {
        format!(
            "{} banks' lowest stops floored by their pit under every car",
            lowest.len()
        )
    } else {
        format!("lowest stops with a car over no pit floor: {bare:?}")
    };
    Ok(Outcome::new(
        check_id(check::SHAFT_FLOORS)?,
        tower_element(tower)?,
        passed,
        &message,
    )?)
}
