//! The Roof's boxes Towers' checks read: [`RoofEnvelope`] (`seoul_roof.roof_envelopes`, Ids `house.roof.<role>.<n:03d>`)
//! and [`ShoePair`] (`seoul_towers_roof_seat.shoe_pairs`: a shoe's box with the spring it seats).

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::facts::spring::RoofSpring;

/// What an envelope boxes (`seoul_roof_envelopes.ENV_SPINE`, `ENV_MOUTH`, `ENV_TOWER_EDGE`, `ENV_SHELL`, and the
/// seat's `SHOE_ROLE` for a shoe's box).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum EnvelopeRole {
    /// A spine's run.
    Spine,
    /// A mouth's edge beam.
    MouthEdge,
    /// A tower edge.
    TowerEdge,
    /// A tile of the shell.
    Shell,
    /// A shoe (Towers').
    Shoe,
}

/// A box: its Id, role, centre, size (along, across, up) and plan yaw (degrees), as `rig_envelopes`' records are.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofEnvelope {
    /// The Id.
    pub id: String,
    /// What it boxes.
    pub role: EnvelopeRole,
    /// The centre, studs.
    pub c: Vec3,
    /// The size (along, across, up).
    pub s: Vec3,
    /// The plan yaw, degrees.
    pub yaw: f64,
}

/// A shoe's box and the spring it seats.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShoePair {
    /// The shoe's box (role [`EnvelopeRole::Shoe`]).
    pub envelope: RoofEnvelope,
    /// The spring it seats.
    pub spring: RoofSpring,
}
