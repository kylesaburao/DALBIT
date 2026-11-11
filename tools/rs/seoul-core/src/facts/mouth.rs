//! The edge beams' facts Stadium's forks read: [`EndFrame`] (`seoul_roof_edges.EndFrame`, a beam's end at a spring,
//! without the shoes or the spine curves) and [`MouthPlan`] (`seoul_roof_edges.Mouth`'s plan: its axis, stations,
//! ends, oak lengths and the station joints between them).

use geom::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

use crate::facts::tower_key::TowerKey;

/// Which end of a tower's two edge beams a frame closes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum EndSide {
    /// The tower's left edge beam (`ROLE_EDGE_L`).
    Left,
    /// The tower's right edge beam (`ROLE_EDGE_R`).
    Right,
}

/// A plane: a point on it and its unit normal.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Plane {
    /// A point on the plane.
    pub point: Vec3,
    /// Its unit normal.
    pub normal: Vec3,
}

/// A beam's end at a spring.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct EndFrame {
    /// The tower.
    pub tower: TowerKey,
    /// Which of its beams.
    pub side: EndSide,
    /// The end face's centre.
    pub point: Vec3,
    /// The plan direction into the beam.
    pub dir: Vec2,
    /// The end face's plane (skew to the beam where the end is cut on a member's face).
    pub plane: Plane,
}

/// A station between two oak lengths (`seoul_roof_edges.Joint`; named apart from the towers' joint records).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StationJoint {
    /// The station's point on the axis.
    pub at: Vec3,
    /// How far the lengths draw back from it.
    pub pull: f64,
    /// The steel core's axis ends through it.
    pub core: [Vec3; 2],
}

/// A mouth's plan, as Stadium's forks read it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MouthPlan {
    /// The mouth's index (the seat it starts at, in seat order).
    pub k: u32,
    /// The beam's axis: its ends at the two end faces.
    pub axis: [Vec3; 2],
    /// Each station's distance along the axis from seat k's end face.
    pub stations: Vec<f64>,
    /// Its two ends, seat k's first.
    pub ends: [EndFrame; 2],
    /// The oak lengths' axis ends, from seat k's end.
    pub lengths: Vec<[Vec3; 2]>,
    /// The station joints between length j and j + 1.
    pub joints: Vec<StationJoint>,
}
