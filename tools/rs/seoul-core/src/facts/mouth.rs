//! The edge beams' facts Stadium's forks read: [`EndFrame`] (`seoul_roof_edges.EndFrame`, a beam's end at a spring,
//! without the shoes or the spine curves), [`MouthPlan`] (`seoul_roof_edges.Mouth`'s plan: its axis, stations,
//! ends, oak lengths and the station joints between them, with [`MouthEnd`] per end) and [`MouthTrim`] (its light
//! line, fills and housings, and which keep-outs are the beam).

use geom::{Solid, Vec2, Vec3};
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
    /// Its two ends as the forks read them, seat k's first; `None` until the Roof's mouth node fills them.
    #[serde(default)]
    pub end_details: Option<[MouthEnd; 2]>,
}

/// How a mouth's end meets what it springs from (`seoul_roof_edges.EndFrame.role`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum EndRole {
    /// A spring with its bronze end plate (`ROLE_EDGE_L` or `ROLE_EDGE_R`).
    Plate,
    /// Where the mouth runs on into its return: no plate (`ROLE_MEET`).
    Meet,
}

/// A springer wedge's two leg ends (`seoul_roof_edges.Wedge`'s `u` and `f`; the right angle and thickness are the
/// Roof's).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct WedgeLegs {
    /// The leg end along the wedge's local +Y (its top corner on a level wedge).
    pub u: Vec3,
    /// The leg end along its local -Z (its foot).
    pub f: Vec3,
}

/// A mouth's end as Stadium's forks read it (`seoul_stadium_wall_forks_geom.end_face` and `beam_of`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MouthEnd {
    /// Plate or Meet.
    pub role: EndRole,
    /// Where the beam's own rows stop, at its axis height: the end plate's outer face, or at a Meet end the middle of
    /// its level wedge's vertical leg (`end_face`).
    pub face: Vec3,
    /// The end plate's inner bottom edge's middle, where the springer's underside starts (the first wedge's `f`).
    pub spring_from: Vec3,
    /// Where the springing length's underside starts, its end's bottom corner (the second wedge's `f`).
    pub spring_to: Vec3,
    /// The springer's wedges' legs, in the Roof's order.
    pub wedges: Vec<WedgeLegs>,
}

/// A mouth's trim as the forks and their glass read it (`rust-production-stadium.md` section 3.1): its rows' solids by
/// component, which of the mouth node's `structure` keep-outs are the edge beam, and which light-line strips carry a
/// Soffit light. The same solids stay `structure` for the Roof's fills; the trim is reserved again as `mouth-trim`,
/// and each Soffit-lit strip's bottom face as `line-front`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct MouthTrim {
    /// The mouth's index ([`MouthPlan::k`]).
    pub k: u32,
    /// The light line's strips, one per oak length from seat k's end (`light_line`).
    pub line: Vec<Solid>,
    /// The glow wedges and pads at the line's corner bends (`light_fill`).
    pub line_fill: Vec<Solid>,
    /// The uplights' bronze housings (`uplight`).
    pub housings: Vec<Solid>,
    /// The indices, in the mouth node's keep-outs, of the `structure` entries that are the edge beam.
    pub beam: Vec<usize>,
    /// The indices in [`MouthTrim::line`] of the strips that carry a Soffit line light (`Mouth.lit`).
    pub soffit_lit: Vec<usize>,
}
