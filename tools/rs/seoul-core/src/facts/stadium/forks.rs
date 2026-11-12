//! The joints' and forks' facts the Towers read: a collar's opening ([`JointQuad`], `seoul_stadium_joint_block.Quad`),
//! a tie end plate's rect on its tower's face ([`FaceCut`], `seoul_stadium_wall_forks.FaceCut`) with each tower's
//! list ([`TowerFaceCuts`]), and the pier bearings the forks stand on ([`ForkBearings`]). The fork clearances are
//! `facts::zones::ForkClearances`.

use geom::Vec2;
use serde::{Deserialize, Serialize};

use crate::facts::tower_key::TowerKey;

/// The collar's opening (`Quad`, `seoul_stadium_joint_block.py:115-123`; `opening`, `:230`): plan points on the
/// collar's face and the shaft's on the lo and hi end rays, `z0` to `z1`.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointQuad {
    /// `face_a`.
    pub face_a: Vec2,
    /// `face_b`.
    pub face_b: Vec2,
    /// `shaft_a`.
    pub shaft_a: Vec2,
    /// `shaft_b`.
    pub shaft_b: Vec2,
    /// `z0`.
    pub z0: f64,
    /// `z1`.
    pub z1: f64,
}

/// A tie end plate's rect on its tower's face (`FaceCut`, `seoul_stadium_wall_forks.py:278`): its two side edges'
/// points (plan, `a` before `b` along the facet's direction), its bottom and top.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct FaceCut {
    /// `a`.
    pub a: Vec2,
    /// `b`.
    pub b: Vec2,
    /// `z0`.
    pub z0: f64,
    /// `z1`.
    pub z1: f64,
}

/// One tower's face cuts (`face_cuts`' dict entry, `seoul_stadium_wall_forks.py:281`), in the shell's seat order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TowerFaceCuts {
    /// The tower.
    pub tower: TowerKey,
    /// Its cuts.
    pub cuts: Vec<FaceCut>,
}

/// The pier bearings a fork stands on (`fork_bearings`, `seoul_stadium_wall_forks.py:232`): archive degrees, in
/// `pier_bearings`' order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ForkBearings {
    /// The bearings.
    pub bearings: Vec<f64>,
}
