//! Ranges and zones: [`DryZone`] (`seoul_roof.dry_zone`, the client page's `SeoulShowPlan.Roof`), [`HousedRange`]
//! (`seoul_roof_fit.housed_ranges`) and [`ForkClearances`] (`seoul_stadium_wall_forks_checks.fork_clearances`).

use geom::Vec2;
use serde::{Deserialize, Serialize};

/// The dry zone under the roof: convex plan pieces of its outline and its heights.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DryZone {
    /// The outline's convex pieces, each counter-clockwise.
    pub polygons: Vec<Vec<Vec2>>,
    /// Its floor (`STREET_Z`).
    pub z_min: f64,
    /// The roof's lowest underside over it.
    pub z_max: f64,
    /// The roof's highest S over it.
    pub z_top: f64,
}

/// A z range, bottom first.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct ZRange {
    /// The bottom.
    pub z0: f64,
    /// The top.
    pub z1: f64,
}

/// A rig column its tower houses, with the merged z ranges it is housed over (lowest first).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct HousedRange {
    /// The column's envelope Id.
    pub column: String,
    /// Its housed ranges, merged where they meet or overlap.
    pub ranges: Vec<ZRange>,
}

/// The least distances from the Stadium's fork family to the Roof's rows, each at most the forks' `REACH` (and
/// `REACH` when either section's rows are absent).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct ForkClearances {
    /// To the Roof's rows other than the mouths' and the tower edges' (`RIB_CLEAR`).
    pub rib_clear: f64,
    /// To the tower edges' rows (`TOWER_EDGE_CLEAR`).
    pub tower_edge_clear: f64,
}
