//! The Stadium's plan facts: the openings' spans in the glazing line ([`Span`], `seoul_stadium_drum.opening_spans`),
//! the regions they keep clear ([`Region`]), the arch over the arrival ([`Arch`]), the end screens ([`Screen`],
//! `seoul_stadium_joints.Screen`), the pier table ([`PierTable`], `seoul_stadium_wall_grid.piers`), what the drum's
//! builders share ([`DrumPlan`], `seoul_stadium_drum.Plan`) and the floors' openings ([`Openings`],
//! `seoul_stadium.peer_openings`). Archive metres and degrees unless a field says plan studs.

use std::collections::BTreeMap;

use geom::Vec2;
use serde::{Deserialize, Serialize};

/// An opening's kind in the glazing line (`KIND_EXIT`, `KIND_JOINT`, `KIND_ARRIVAL`, `seoul_stadium_drum.py:121`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum SpanKind {
    /// `exit`.
    Exit,
    /// `joint`.
    Joint,
    /// `arrival`.
    Arrival,
}

/// One opening's span in the glazing line (`_span`'s dict, `seoul_stadium_drum.py:330-335`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Span {
    /// `key`: the opening's key (`Exit01`, `GalleryA`, `Arrival`).
    pub key: String,
    /// `kind`.
    pub kind: SpanKind,
    /// `sourceId`: the opening's archive or house id.
    pub source_id: String,
    /// `deg`: its axis, archive degrees.
    pub deg: f64,
    /// `half`: its half width on the glazing line.
    pub half: f64,
    /// `halfDeg`: `half` as degrees on the glazing radius.
    pub half_deg: f64,
    /// `a0`: `deg - halfDeg`.
    pub a0: f64,
    /// `a1`: `deg + halfDeg`.
    pub a1: f64,
    /// `head`: its head height.
    pub head: f64,
}

/// A half-plane `a x + b y + c >= 0` (`HalfPlane`, `seoul_stadium_drum.py:87`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct HalfPlane {
    /// `a`.
    pub a: f64,
    /// `b`.
    pub b: f64,
    /// `c`.
    pub c: f64,
}

/// A convex region, the intersection of its half-planes (`Region`, `seoul_stadium_drum.py:88`).
pub type Region = Vec<HalfPlane>;

/// The band's underside over the arrival, in the unrolled glazing line (`seoul_stadium_drum.Arch`'s fields,
/// `seoul_stadium_drum.py:363-381`): `u = k * chord + s` along facet `k`'s inner chord.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Arch {
    /// `chord`: a facet's inner chord.
    pub chord: f64,
    /// `u0`: the ARCH_FROM spring's u.
    pub u0: f64,
    /// `u1`: the ARCH_TO spring's u.
    pub u1: f64,
    /// `k0`: the facet of `u0`.
    pub k0: u32,
    /// `k1`: the facet of `u1`.
    pub k1: u32,
    /// `crown_u`: the arrival axis's u.
    pub crown_u: f64,
    /// `radii`: the two arcs' radii, spring `u0` side first.
    pub radii: [f64; 2],
    /// `spring_degs`: the springs' archive degrees.
    pub spring_degs: [f64; 2],
}

/// An end screen (`seoul_stadium_joints.Screen`, `seoul_stadium_joints.py:112`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Screen {
    /// `key`: its joint's key.
    pub key: String,
    /// `number`: from 1.
    pub number: u32,
    /// `k0`: its first facet.
    pub k0: u32,
    /// `k1`: its last facet (inclusive).
    pub k1: u32,
    /// `z0`: its floor.
    pub z0: f64,
}

/// A pier bearing's kind (`KIND_GRADE` .. `KIND_NONE`, `seoul_stadium_wall_grid.py:39-44`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum PierKind {
    /// `grade`.
    Grade,
    /// `exit`.
    Exit,
    /// `arrival`.
    Arrival,
    /// `arch`.
    Arch,
    /// `joint`.
    Joint,
    /// `none`.
    None,
}

/// One pier bearing's row (`seoul_stadium_wall_grid.Pier`, `seoul_stadium_wall_grid.py:63-70`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Pier {
    /// `bearing`: archive degrees.
    pub bearing: f64,
    /// `kind`.
    pub kind: PierKind,
    /// `exit`: the exit beside it.
    pub exit: Option<String>,
    /// `gallery`: the joint's gallery it stands in.
    pub gallery: Option<String>,
    /// `tower`: that joint's tower name.
    pub tower: Option<String>,
    /// `foot`: its foot, plan studs above the street.
    pub foot: f64,
}

/// The pier table (`seoul_stadium_wall_grid.piers`, `seoul_stadium_wall_grid.py:112-114`), in `pier_bearings` order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PierTable {
    /// The rows.
    pub piers: Vec<Pier>,
}

/// What the drum's builders share (`seoul_stadium_drum.Plan`'s fields, `seoul_stadium_drum.py:449-479`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DrumPlan {
    /// `spans`.
    pub spans: Vec<Span>,
    /// `omitted`: the omitted archive ids, sorted.
    pub omitted: Vec<String>,
    /// `arcs`: per facet, its fascia arc's archive id.
    pub arcs: BTreeMap<u32, String>,
    /// `glazing_keep`: each span's region in the glazing line.
    pub glazing_keep: Vec<Region>,
    /// `outside_keep`: each span's region outside it.
    pub outside_keep: Vec<Region>,
    /// `arch`.
    pub arch: Arch,
    /// `screens`.
    pub screens: Vec<Screen>,
    /// `ring_under`: the ring beam's underside.
    pub ring_under: f64,
    /// `arch_h`: the arch beam's height.
    pub arch_h: f64,
    /// `shoe_top`: an outer pier's shoe's top over its foot.
    pub shoe_top: f64,
    /// `pier_keep`: the built piers' shoe strips.
    pub pier_keep: Vec<Region>,
    /// `grade_keep`: the grade piers' strips.
    pub grade_keep: Vec<Region>,
    /// `shoe_keep`: the grade piers' shoe strips.
    pub shoe_keep: Vec<Region>,
    /// `reveal`: the Roof's `JOINT_REVEAL` in metres.
    pub reveal: f64,
    /// `core_inset`: the Roof's `CORE_INSET` in metres.
    pub core_inset: f64,
    /// `stations`: the ring facets without a grade pier's line.
    pub stations: Vec<u32>,
    /// `station_keep`: each station's reveal strip.
    pub station_keep: Vec<Region>,
}

/// Where people step off the floor onto a stair (`seoul_stadium.StepOff`, `seoul_stadium.py:138-142`): plan studs,
/// and the plan yaw of the way down.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct StepOff {
    /// `x`.
    pub x: f64,
    /// `y`.
    pub y: f64,
    /// `yaw`.
    pub yaw: f64,
}

/// The openings in the floors (`seoul_stadium.peer_openings`, `seoul_stadium.py:476-481`, with `heads_openings`'
/// keys in its order): plan-stud convex polygons, counter-clockwise, and the step-offs parallel to them.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Openings {
    /// `risers`: Production's riser boxes.
    pub risers: Vec<Vec<Vec2>>,
    /// `wells`: the concourse wells, by name.
    pub wells: Vec<Vec<Vec2>>,
    /// `wellSteps`.
    pub well_steps: Vec<StepOff>,
    /// `arrival`: the arrival well.
    pub arrival: Vec<Vec<Vec2>>,
    /// `arrivalSteps`.
    pub arrival_steps: Vec<StepOff>,
    /// `deck`: the spiral stair's pieces.
    pub deck: Vec<Vec<Vec2>>,
    /// `deckSteps`.
    pub deck_steps: Vec<StepOff>,
    /// `lobbies`: the concourse slab's pieces under the towers' lobby floors.
    pub lobbies: Vec<Vec<Vec2>>,
}
