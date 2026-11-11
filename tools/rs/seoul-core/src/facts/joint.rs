//! A tower's joint with the stadium drum (`studio/context/seoul_towers_joint.py`'s record, s4's; brief 42 answers
//! 88, 89, 91, 96, 99, 105 and 106) and the stadium's [`Joint`] (`seoul_stadium.Joint`): the gallery a tower stands
//! at. Plan studs; angles plan degrees. Coordinates are raw `f64`, as the Python keeps them.

use geom::Vec2;
use serde::{Deserialize, Serialize};

use crate::facts::tower_key::TowerKey;

/// The opening in the drum's glazing at a joint (`J_OPENING`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Opening {
    /// `halfDeg`: from the gallery's bearing to the nearer exit either side, plus the exit's half clear and frame on
    /// the glazing radius, degrees.
    pub half_deg: f64,
    /// `edges`: the opening's two edge points on the seam, counter-clockwise about the root.
    pub edges: [Vec2; 2],
    /// `width`: the edges' distance.
    pub width: f64,
}

/// The foot ring (`J_RING`): for a kit tower, its collar's outline.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointRing {
    /// `outline`: counter-clockwise.
    pub outline: Vec<Vec2>,
    /// `topZ`: `TERRACE_Z`, the house lobby's double height (`LOBBY_TOP`).
    pub top_z: f64,
}

/// The terrace (`J_TERRACE`): for a kit tower its z alone, the collar's top (its ledge's ends are the terrace
/// module's, so a kit tower's record has no `ends`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointTerrace {
    /// `z`: the collar's top.
    pub z: f64,
}

/// One tower's joint record (`seoul_towers_joint.joint`'s dict), every field.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointRecord {
    /// `key`: the tower.
    pub key: TowerKey,
    /// `name`: the tower's English name (`NEEDLE`, `GUST`, `SKY GATE`).
    pub name: String,
    /// `centre`: the grade outline's vertex mean (`seoul_towers_kit.centre`).
    pub centre: Vec2,
    /// `face`: the collar's drum-facing points between the opening's end rays (their crossings and the vertices
    /// between), counter-clockwise about the root.
    pub face: Vec<Vec2>,
    /// `opening`.
    pub opening: Opening,
    /// `seam`: the glazing's outer face, the drum's ring at its vertex radius.
    pub seam: Vec<Vec2>,
    /// `crescent`: the polygon between the seam and the face over the opening's span, counter-clockwise.
    pub crescent: Vec<Vec2>,
    /// `gaps`: the face-to-plinth gap along each end ray.
    pub gaps: [f64; 2],
    /// `ring`.
    pub ring: JointRing,
    /// `terrace`.
    pub terrace: JointTerrace,
    /// `arch_spring`: where the arrival side's end ray meets the collar, for the towers at the arch's galleries; else
    /// None.
    pub arch: Option<Vec2>,
}

/// A gallery and the tower standing at it (`seoul_stadium.Joint`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Joint {
    /// The gallery's key (`seoul_stadium_dims.GALLERIES`).
    pub gallery: String,
    /// The gallery's bearing, archive degrees.
    pub deg: f64,
    /// The tower's English name.
    pub tower_name: String,
    /// The tower's joint record.
    pub record: JointRecord,
}
