//! The near ring's turning designs: `dragon_garden` and `lotus_star`.

use serde::{Deserialize, Serialize};

/// Dragon Garden's open-frame crown (`crown`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct DragonCrown {
    /// Height, studs.
    pub h: f64,
    /// Ring levels.
    pub levels: u32,
    /// Further turn, degrees.
    pub twist: f64,
    /// The top half side, a share.
    pub narrow: f64,
    /// The ring beams' section.
    pub beam: f64,
    /// The posts' section.
    pub post: f64,
}

/// SE's twisting dragon (`DESIGNS["dragon_garden"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct DragonGarden {
    /// The part estimate.
    pub target: u32,
    /// The half side at the ground.
    pub side: f64,
    /// The half side at the crown base.
    pub side_top: f64,
    /// The z where the twist starts, studs.
    pub twist_from: f64,
    /// The twist at the knot, degrees.
    pub twist: f64,
    /// The knot floor, a share of the twisting height.
    pub knot: f64,
    /// The knot's height, studs.
    pub knot_h: f64,
    /// The open garden breaks' z, studs, from the ground up.
    pub gardens: Vec<f64>,
    /// A garden break's height, studs.
    pub garden_h: f64,
    /// The garden deck, studs.
    pub deck: f64,
    /// The glass core, a share.
    pub core: f64,
    /// The knot's glass core, a share.
    pub knot_core: f64,
    /// Columns per side.
    pub cols: u32,
    /// The columns' radius.
    pub col_r: f64,
    /// Trees per side.
    pub trees: u32,
    /// Trees per side at the knot.
    pub knot_trees: u32,
    /// Canopy sizes, studs.
    pub tree: [f64; 2],
    /// Floors per straight run of a corner spine.
    pub helix: u32,
    /// A spine's section, studs.
    pub spine: f64,
    /// The open-frame crown.
    pub crown: DragonCrown,
}

/// Dragon Garden as context_plan.py's literal writes it; `DESIGNS` extends `gardens` to the ground.
pub(super) fn dragon_garden() -> DragonGarden {
    DragonGarden {
        target: 1300,
        side: 0.7,
        side_top: 0.6,
        twist_from: -600.0,
        twist: 60.0,
        knot: 0.5,
        knot_h: 80.0,
        gardens: vec![-300.0, 140.0, 880.0, 1180.0],
        garden_h: 40.0,
        deck: 4.0,
        core: 0.45,
        knot_core: 0.3,
        cols: 3,
        col_r: 3.0,
        trees: 2,
        knot_trees: 3,
        tree: [14.0, 22.0],
        helix: 5,
        spine: 3.0,
        crown: DragonCrown {
            h: 160.0,
            levels: 4,
            twist: -40.0,
            narrow: 0.8,
            beam: 3.0,
            post: 2.0,
        },
    }
}

/// Lotus Star's star-point fins (`fin`), studs.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Fin {
    /// Width.
    pub w: f64,
    /// Depth.
    pub d: f64,
}

/// Lotus Star's stepped cap (`cap`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LotusCap {
    /// Height, studs.
    pub h: f64,
    /// Disc radii, shares of the top half side.
    pub discs: Vec<f64>,
    /// Disc height, a share.
    pub disc_h: f64,
}

/// Lotus Star's petal rings (`petal`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Petal {
    /// Petals per ring.
    pub n: u32,
    /// A petal's square side, studs.
    pub size: f64,
    /// Thickness, studs.
    pub t: f64,
    /// Tilt per ring, degrees.
    pub tilt: [f64; 2],
    /// Foot z over the cap base per ring.
    pub z: [f64; 2],
    /// The foot radius, a share.
    pub r: f64,
}

/// SW's octagram becoming a sixteen-pointed star (`DESIGNS["lotus_star"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct LotusStar {
    /// The part estimate.
    pub target: u32,
    /// Each square's half side.
    pub side: f64,
    /// Tier tops, shares of the top.
    pub setbacks: Vec<f64>,
    /// Tier sizes.
    pub scales: Vec<f64>,
    /// Above this share of the top the star has sixteen points.
    pub morph: f64,
    /// The eight-point plan's squares, degrees.
    pub yaws8: Vec<f64>,
    /// The sixteen-point plan's squares, degrees.
    pub yaws16: Vec<f64>,
    /// The star-point fins.
    pub fin: Fin,
    /// Mullion spacing on the exposed faces, studs.
    pub mullion: f64,
    /// The stepped cap.
    pub cap: LotusCap,
    /// The petal rings.
    pub petal: Petal,
}

pub(super) fn lotus_star() -> LotusStar {
    LotusStar {
        target: 1750,
        side: 0.62,
        setbacks: vec![0.3, 0.55, 0.75],
        scales: vec![1.0, 0.9, 0.8, 0.7],
        morph: 0.62,
        yaws8: vec![0.0, 45.0],
        yaws16: vec![0.0, 22.5, 45.0, 67.5],
        fin: Fin { w: 2.0, d: 6.0 },
        mullion: 32.0,
        cap: LotusCap {
            h: 60.0,
            discs: vec![0.95, 0.8, 0.6, 0.38],
            disc_h: 0.12,
        },
        petal: Petal {
            n: 8,
            size: 30.0,
            t: 1.2,
            tilt: [50.0, 25.0],
            z: [0.0, 6.0],
            r: 0.8,
        },
    }
}
