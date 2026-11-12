//! A tower as the Roof reads it: [`RoofTower`] (`seoul_roof.Tower`, its data only: the outline and stone queries are
//! the tower stone evaluator's) and its exposed rig members' faces (`seoul_roof.Member`, from the seat's
//! `kit_members`), each a [`MemberFace`] of the rig's.

use serde::{Deserialize, Serialize};

use crate::facts::rig::MemberFace;
use crate::facts::tower_key::TowerKey;

/// A tower as the Roof reads it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofTower {
    /// The tower's key.
    pub key: TowerKey,
    /// Its English name (`TOWERS`' name column).
    pub name: String,
    /// Its joint's bearing, archive degrees.
    pub bearing: f64,
    /// The joint opening's half-angle, degrees (the joint record's `opening.half`).
    pub half_deg: f64,
    /// Its exposed members in the roof's band, not housed in stone.
    pub members: Vec<MemberFace>,
}
