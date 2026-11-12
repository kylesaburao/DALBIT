//! [`Anchors`]: `SeoulShowPlan.Production.Anchors` (`_anchors`, `seoul_production_client.py:175`), the laser rig's
//! named aim points by `Kit.LaserRigNames.Anchor`, in the Python's order. Plan studs, z above the street, angles in
//! plan degrees.

use geom::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

/// The floor's rim at the first inner wall's top (`Halo`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Halo {
    /// The floor's centre in plan.
    pub centre: Vec2,
    /// The floor's outer radius (`Floor.OuterR`).
    pub radius: f64,
    /// The first inner wall's top (`washZ1`).
    pub z: f64,
}

/// The clearance plane (`Ceiling`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Ceiling {
    /// Its height: the floor plus Kit's `Clearance.OverFloor`.
    pub z: f64,
}

/// A ring gap's heights (`Z`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct GapHeights {
    /// The built height.
    pub built: f64,
    /// The lowest, the built less the ring's travel.
    pub lowest: f64,
}

/// One clear window of the ring rig (`seoul_production_emitters.ring_gaps`, `seoul_production_emitters.py:225`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RingGap {
    /// Its inner radius.
    pub inner_r: f64,
    /// Its outer radius.
    pub outer_r: f64,
    /// Its first plan angle.
    pub from: f64,
    /// Its last.
    pub to: f64,
    /// Its heights.
    pub z: GapHeights,
}

/// The concourse roof's band inside the bowl (`seoul_production_emitters.stands`, `seoul_production_emitters.py:300`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Stands {
    /// The first inner wall's radius (`washR`).
    pub inner_r: f64,
    /// The glazing's radius (`glazingR`).
    pub outer_r: f64,
    /// The concourse roof's top (`washZ1`).
    pub z_min: f64,
    /// The drum's top (`drumTop`).
    pub z_max: f64,
}

/// The anchors.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Anchors {
    /// Over the floor's centre, midway from the clearance plane to the rings' lowest underside at the trough.
    pub stage: Vec3,
    /// `Spots.Floor.Centre`.
    pub floor_centre: Vec3,
    /// The floor's rim.
    pub halo: Halo,
    /// The clearance plane.
    pub ceiling: Ceiling,
    /// The ring rig's clear windows, cut at the cross members and hangers.
    pub ring_gaps: Vec<RingGap>,
    /// The stands' band.
    pub stands: Stands,
}
