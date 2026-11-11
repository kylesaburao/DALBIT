//! The Roof's primaries Towers and Stadium read: [`Truss`] (`seoul_roof.Truss`), [`RoofBand`] (`seoul_roof.roof_band`)
//! and [`RoofHeights`] (`seoul_roof.heights` with the spring and deck lines).

use serde::{Deserialize, Serialize};

/// A radial truss as the archive draws it (its chords; `seoul_roof.Truss`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Truss {
    /// Its line's plan bearing about the stage, radians.
    pub angle: f64,
    /// Its centre height, studs above the street.
    pub z: f64,
    /// Its width over the chords, studs.
    pub w: f64,
    /// Its depth over the chords, studs.
    pub h: f64,
}

/// The Roof's band: the z range the roof's members occupy at the towers (`seoul_roof.roof_band`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofBand {
    /// The band's bottom, studs above the street.
    pub z0: f64,
    /// The band's top.
    pub z1: f64,
}

/// The Roof's design heights after the lowering (`seoul_roof.heights`) and the lines derived from them.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RoofHeights {
    /// S at the plan root (the stage centre).
    pub centre_z: f64,
    /// S at each mouth's crown.
    pub crown_z: f64,
    /// The springs' height.
    pub spring_z: f64,
    /// The deck line at the springs.
    pub deck_z: f64,
}
