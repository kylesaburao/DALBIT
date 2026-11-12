//! The Roof's springs and spine curves: [`RoofSpring`] (`seoul_roof.roof_springs`, nine: per tower in seat order its
//! spine, then its left and right edge) and [`SpineCurve`] (`seoul_roof.spine_curves`).
//!
//! The two carry different spring points: [`RoofSpring::point`] is the face point (where the member meets the tower's
//! face), [`SpineCurve::spring`] the curve's first point, the cut point when the curve is cut at a fin or a member's
//! clearance (`seoul_roof.py:846`).

use geom::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

use crate::facts::section::MemberSection;
use crate::facts::tower_key::TowerKey;

/// Which member a spring ends (`seoul_roof.ROLE_SPINE`, `ROLE_EDGE_L`, `ROLE_EDGE_R`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum SpringRole {
    /// The tower's spine.
    Spine,
    /// The edge beam on the tower's left (its mouth's, or the return's when it lands there).
    EdgeL,
    /// The edge beam on the tower's right.
    EdgeR,
}

/// A member's end on a tower: where Towers seats its shoe and Production hangs its spine.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofSpring {
    /// The tower.
    pub tower: TowerKey,
    /// The member.
    pub role: SpringRole,
    /// The end face's centre on the tower's face (the face point), studs.
    pub point: Vec3,
    /// The member's plan direction at its end.
    pub dir: Vec2,
    /// The member's section at its end.
    pub section: MemberSection,
}

/// A spine's centre line from its spring.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct SpineCurve {
    /// The tower.
    pub tower: TowerKey,
    /// The curve's spring: the face point, or the cut point when the curve is cut.
    pub spring: Vec3,
    /// The centre points from the spring end (`SPINE_SAMPLES` before a cut).
    pub points: Vec<Vec3>,
    /// The spine's section.
    pub section: MemberSection,
}
