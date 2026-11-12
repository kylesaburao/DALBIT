//! The Roof's edge at the towers Towers reads: [`RoofEdge`] (`seoul_roof.roof_edge`, the tower edge chain at the deck
//! line), [`RoofReturn`] (`seoul_roof.roof_return`) and [`LineBand`] (the return's light line as one band).

use geom::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

use crate::facts::section::MemberSection;
use crate::facts::tower_key::TowerKey;

/// A tower's edge chain at its seat's deck line.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofEdge {
    /// The tower.
    pub tower: TowerKey,
    /// The chain's points, z the seat's deck line.
    pub chain: Vec<Vec3>,
}

/// The arrival mouth's return.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofReturn {
    /// The tower it lands on.
    pub tower: TowerKey,
    /// Its ends `[E, J]` at the deck line.
    pub points: [Vec3; 2],
    /// Its section (`EDGE_W` by `EDGE_H`).
    pub section: MemberSection,
}

/// The return's light line as one band: its plan polygon, its underside height and its top.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LineBand {
    /// The band's plan polygon, counter-clockwise.
    pub polygon: Vec<Vec2>,
    /// Its underside, studs above the street.
    pub z: f64,
    /// Its top (the underside plus the band's depth), studs above the street.
    pub top: f64,
}
