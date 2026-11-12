//! The show tables' facts: [`Spots`] (`seoul_production_spots.spots`, `seoul_production_spots.py:84`), [`Detail`]
//! (`detail`, `:108`), [`MonitorRow`] (`seoul_production_monitors.place`, `seoul_production_monitors.py:128`),
//! [`SoundPoint`] (`sound_points`, `seoul_production_spots.py:48`) and [`LaserSets`] (`seoul_production_laserrows
//! .layout`, `seoul_production_laserrows.py:226`). Plan studs, z above the street, plan yaws in degrees; fields in
//! the Python's order.

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::facts::peers::RigBox;

/// A DJ set (`Spots.Sets`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DjSpot {
    /// The set's id.
    pub id: String,
    /// Its number.
    pub set: u32,
    /// The plan yaw its DJs face.
    pub facing: f64,
    /// Its stands, left to right as they face.
    pub stands: Vec<Vec3>,
}

/// A stand's walk from the spiral stair's step-off (`Spots.Approach`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Approach {
    /// The set's number.
    pub set: u32,
    /// The stand's number.
    pub stand: u32,
    /// The walk's points.
    pub points: Vec<Vec3>,
}

/// The DJs' walk band (`Spots.Walk`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Walk {
    /// Its inner radius.
    pub r0: f64,
    /// Its outer radius.
    pub r1: f64,
    /// The plan yaw of the side its walk between the sets passes.
    pub via: f64,
}

/// The stage parapet, where the stage jets stand (`Spots.Stage`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Parapet {
    /// Its centreline's radius.
    pub parapet_r: f64,
    /// Its top.
    pub parapet_top: f64,
}

/// The dance floor (`Spots.Floor`, `_floor`, `seoul_production_spots.py:69`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Floor {
    /// Its centre.
    pub centre: Vec3,
    /// Its inner radius (`stageR`).
    pub inner_r: f64,
    /// Its outer radius (`washR` less `FLOOR_EDGE_MARGIN`).
    pub outer_r: f64,
    /// Its height.
    pub z: f64,
    /// The boxes no one stands in: the fences', then the monitor masts' clear squares.
    pub exclusions: Vec<RigBox>,
}

/// The venue's zone box (`Spots.Zone`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Zone {
    /// Its least corner.
    pub min: Vec3,
    /// Its greatest corner.
    pub max: Vec3,
}

/// The spots.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Spots {
    /// The DJ sets, the main set first.
    pub sets: Vec<DjSpot>,
    /// Each stand's approach.
    pub approach: Vec<Approach>,
    /// The walk band.
    pub walk: Walk,
    /// The parapet.
    pub stage: Parapet,
    /// The floor.
    pub floor: Floor,
    /// The grand and joint entrances' keys.
    pub entrances: Vec<String>,
    /// The exits' keys.
    pub exits: Vec<String>,
    /// The zone.
    pub zone: Zone,
}

/// Each fixture role's model size (`Detail.Fixture`, `_fixture_sizes`, `seoul_production_spots.py:36`), in the
/// Python's role order.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct FixtureSizes {
    /// `MovingHead`.
    pub moving_head: Vec3,
    /// `RingMovingLight`.
    pub ring_moving_light: Vec3,
    /// `LaserProjector`.
    pub laser_projector: Vec3,
    /// `RingLaser`.
    pub ring_laser: Vec3,
    /// `LedBar`.
    pub led_bar: Vec3,
    /// `HazeCabinet`.
    pub haze_cabinet: Vec3,
    /// `LineArrayModule`.
    pub line_array_module: Vec3,
    /// `MainArrayModule`.
    pub main_array_module: Vec3,
}

/// The `Detail` table.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Detail {
    /// A ring chord's greatest sag (`_sag_limit`).
    pub ring_sag: f64,
    /// The ladder rungs' greatest pitch.
    pub climb_pitch: f64,
    /// The lowest a laser beam passes (Kit's laser rule).
    pub laser_min_z: f64,
    /// The gate leaf's clearance each side.
    pub gate_clearance: f64,
    /// The fixture sizes.
    pub fixture: FixtureSizes,
}

/// A perimeter monitor (`Monitors`), moved along its ring when a stair well's keep-out holds it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MonitorRow {
    /// Its archive id.
    pub id: String,
    /// Where it stands.
    pub position: Vec3,
    /// Its archive point.
    pub archive: Vec3,
    /// Whether it moved.
    pub moved: bool,
}

/// A sound point (`SoundPoints`): a pylon's or a PA hang's modules' mean.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SoundPoint {
    /// Its name (`Pylon01`..`Pylon08`, `Pa01`..`Pa10`).
    pub name: String,
    /// Its position.
    pub position: Vec3,
    /// Its first module's aim.
    pub yaw: f64,
}

/// An emitter of a new laser set (`layout`'s `Emitters`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Emitter {
    /// Its lens.
    pub position: Vec3,
    /// Its plan azimuth about the floor's centre.
    pub azimuth: f64,
    /// Its plan yaw.
    pub yaw: f64,
    /// Its tilt, degrees.
    pub tilt: f64,
    /// Its set's name (a Kit `Rig.Sets` key).
    pub set: String,
    /// Its number in its set, from 1.
    pub number: u32,
    /// Its fixture id.
    pub id: String,
    /// Its binding key.
    pub binding_key: String,
    /// Its neighbour group's key.
    pub cluster: String,
    /// Its aim's name (a Kit `Rig.Aims` key).
    pub aim: String,
    /// Its post's id.
    pub mount: String,
}

/// An emitter's post (`layout`'s `Posts`, `_posts`, `seoul_production_laserrows.py:164`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LaserPost {
    /// Its house id (`POST_ID`).
    pub id: String,
    /// Its foot.
    pub position: Vec3,
    /// Its plan yaw.
    pub yaw: f64,
    /// Its top.
    pub top: f64,
    /// Its square section's side.
    pub side: f64,
}

/// A deck set's derived values (`layout`'s `Deck[name]`, `_deck_ring`, `seoul_production_laserrows.py:140`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DeckSet {
    /// The set's name (the Python's key).
    pub set: String,
    /// The ring's radius.
    pub r: f64,
    /// The lens's z at Kit's Low.
    pub z: f64,
    /// The lowest tilt the clearance rule allows on the precision grid.
    pub low: f64,
}

/// The new laser sets as placed (`layout`), less its `Rig` and `Names`, which are Kit's and read from Kit.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct LaserSets {
    /// Every emitter, set by set in Kit's order.
    pub emitters: Vec<Emitter>,
    /// Every post, numbered through the sets.
    pub posts: Vec<LaserPost>,
    /// Each deck set's values, in Kit's set order.
    pub deck: Vec<DeckSet>,
}
