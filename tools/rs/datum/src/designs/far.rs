//! The far ring's designs: `sky_park` and `conservatory_ring`. A setback is (share of the piece's top, size share
//! from there up).

use serde::{Deserialize, Serialize};

use super::FarCrown;
use crate::scalars::PLAIN_MULLION;

/// A Sky Park slab (a `slabs` entry): shares of the slot halves.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Slab {
    /// The centre's x offset.
    pub x: f64,
    /// The centre's y offset.
    pub y: f64,
    /// The half width.
    pub w: f64,
    /// The half depth.
    pub d: f64,
    /// The top, a share of the tower's top.
    pub top: f64,
    /// The setbacks.
    pub setbacks: Vec<[f64; 2]>,
    /// The crown.
    pub crown: FarCrown,
}

/// Sky Park's rice terraces (`terraces`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Terraces {
    /// Terraces.
    pub n: u32,
    /// The highest terrace's top, studs.
    pub z: f64,
    /// The drop per terrace, studs.
    pub drop: f64,
    /// The half width, a share of the slot half.
    pub w: f64,
    /// The solid depth under each, studs.
    pub depth: f64,
    /// The retaining edge's section, studs.
    pub edge: f64,
    /// The retaining edge's height, studs.
    pub edge_h: f64,
    /// The water channel's width, studs.
    pub water: f64,
    /// The hedge's width, studs.
    pub hedge: f64,
    /// Trees per terrace.
    pub trees: Vec<u32>,
    /// Canopy sizes, studs.
    pub tree: [f64; 2],
    /// The canopy's centre height, a share of its size.
    pub canopy_z: f64,
    /// The canopy's height, a share of its size.
    pub canopy_h: f64,
}

/// N-far's resort house (`DESIGNS["sky_park"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct SkyPark {
    /// The part estimate.
    pub target: u32,
    /// The two slabs.
    pub slabs: Vec<Slab>,
    /// Mullion spacing, studs.
    pub mullion: f64,
    /// Setback caps, studs.
    pub cap: f64,
    /// The rice terraces.
    pub terraces: Terraces,
}

pub(super) fn sky_park() -> SkyPark {
    SkyPark {
        target: 2390,
        slabs: vec![
            Slab {
                x: -0.72,
                y: 0.0,
                w: 0.24,
                d: 0.75,
                top: 1.0,
                setbacks: vec![[0.72, 0.85], [0.88, 0.68]],
                crown: FarCrown::Frame {
                    h: 90.0,
                    core: 0.6,
                    post: 4.0,
                },
            },
            Slab {
                x: 0.72,
                y: 0.0,
                w: 0.24,
                d: 0.75,
                top: 0.78,
                setbacks: vec![[0.82, 0.8]],
                crown: FarCrown::Slope {
                    h: 60.0,
                    rise: [1.0, 0.0],
                },
            },
        ],
        mullion: PLAIN_MULLION,
        cap: 3.0,
        terraces: Terraces {
            n: 6,
            z: 500.0,
            drop: 5.0,
            w: 0.62,
            depth: 24.0,
            edge: 1.5,
            edge_h: 2.5,
            water: 4.0,
            hedge: 2.5,
            trees: vec![2, 1, 2, 1, 2, 1],
            tree: [14.0, 20.0],
            canopy_z: 0.6,
            canopy_h: 0.7,
        },
    }
}

/// A Horizon Conservatory tower (a `towers` entry): shares of the slot halves.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ConservatoryTower {
    /// The centre's x offset.
    pub x: f64,
    /// The centre's y offset.
    pub y: f64,
    /// The half side, a share of the slot's half x.
    pub s: f64,
    /// The top, a share of the tower's top.
    pub top: f64,
    /// The setbacks.
    pub setbacks: Vec<[f64; 2]>,
    /// The crown.
    pub crown: FarCrown,
}

/// The conservatory's ring of halls (`ring`): studs, with `half`, `glow`, `lawn`, `plant_w` and `shrub_h` shares.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct HallRing {
    /// The halls' floor z.
    pub z: f64,
    /// The ring's half side, a share.
    pub half: f64,
    /// A hall's width.
    pub w: f64,
    /// A hall's height.
    pub h: f64,
    /// The deck.
    pub deck: f64,
    /// The roof.
    pub roof: f64,
    /// The eave.
    pub eave: f64,
    /// The floor planting.
    pub plant: f64,
    /// The lit ceiling, a share.
    pub glow: f64,
    /// Bronze rib spacing.
    pub rib: f64,
    /// A rib's section.
    pub rib_w: f64,
    /// The roof lawn.
    pub lawn: f64,
    /// Roof shrub spacing.
    pub shrub: f64,
    /// A roof shrub's size.
    pub shrub_w: f64,
    /// The planting strip's width, a share of the hall width.
    pub plant_w: f64,
    /// A shrub's height, a share of its size.
    pub shrub_h: f64,
}

/// S-far's group with a conservatory ring (`DESIGNS["conservatory_ring"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct ConservatoryRing {
    /// The part estimate.
    pub target: u32,
    /// The three towers.
    pub towers: Vec<ConservatoryTower>,
    /// Mullion spacing, studs.
    pub mullion: f64,
    /// Setback caps, studs.
    pub cap: f64,
    /// The ring of halls.
    pub ring: HallRing,
}

pub(super) fn conservatory_ring() -> ConservatoryRing {
    ConservatoryRing {
        target: 3280,
        towers: vec![
            ConservatoryTower {
                x: -0.62,
                y: 0.62,
                s: 0.2,
                top: 1.0,
                setbacks: vec![[0.7, 0.85], [0.86, 0.7]],
                crown: FarCrown::Frame {
                    h: 110.0,
                    core: 0.6,
                    post: 4.0,
                },
            },
            ConservatoryTower {
                x: 0.62,
                y: 0.62,
                s: 0.18,
                top: 0.8,
                setbacks: vec![[0.8, 0.8]],
                crown: FarCrown::Stepped {
                    h: 60.0,
                    steps: vec![0.85, 0.7, 0.55],
                },
            },
            ConservatoryTower {
                x: 0.62,
                y: -0.62,
                s: 0.2,
                top: 0.66,
                setbacks: vec![[0.8, 0.82]],
                crown: FarCrown::Slope {
                    h: 50.0,
                    rise: [0.0, 1.0],
                },
            },
        ],
        mullion: PLAIN_MULLION,
        cap: 3.0,
        ring: HallRing {
            z: 360.0,
            half: 0.62,
            w: 48.0,
            h: 64.0,
            deck: 4.0,
            roof: 4.0,
            eave: 3.0,
            plant: 3.0,
            glow: 0.6,
            rib: 20.0,
            rib_w: 1.5,
            lawn: 0.6,
            shrub: 30.0,
            shrub_w: 8.0,
            plant_w: 0.5,
            shrub_h: 0.7,
        },
    }
}
