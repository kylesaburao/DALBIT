//! The Roof's clearance volumes Towers' checks read ([`RoofEnvelopes`], `seoul_roof.roof_envelopes`, Ids
//! `house.roof.<role>.<n:03d>`): the members' boxes ([`RoofEnvelope`]) and the shell's tiles ([`ShellTile`], each a
//! convex prism, so together they cover the shell's domain exactly); and [`ShoePair`]
//! (`seoul_towers_roof_seat.shoe_pairs`: a shoe's box with the spring it seats).

use geom::Vec3;
use geom::solid::Prism;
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
    /// A tile of the shell ([`ShellTile`]'s Ids).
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

/// A tile of the shell: a convex plan piece of the shell's domain, from the ribs' underside to the skin's top over it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ShellTile {
    /// The Id (`house.roof.shell.<n:03d>`).
    pub id: String,
    /// The prism.
    pub prism: Prism,
}

/// The Roof's envelopes: the members' boxes (spines, mouths with the return, tower edges), then the shell's tiles.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofEnvelopes {
    /// The members' boxes, in order.
    pub members: Vec<RoofEnvelope>,
    /// The shell's tiles, in order.
    pub shell: Vec<ShellTile>,
}
