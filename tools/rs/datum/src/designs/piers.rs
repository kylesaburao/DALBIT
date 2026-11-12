//! The middle ring's designs: `bamboo_prism`, `ink_stone` and `garden_breaks`. Faces are numbered 1 to 4 for N, S,
//! E and W, as context_plan.py numbers them.

use serde::{Deserialize, Serialize};

/// A bamboo culm's cut (a `cuts` entry): the top `h` studs step toward a triangle corner.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Cut {
    /// The corner it steps toward (1 the centre, 2 and 3 the face ends).
    pub anchor: u32,
    /// Steps.
    pub steps: u32,
    /// The cut's height, studs.
    pub h: f64,
}

/// ESE-mid's bamboo culms (`DESIGNS["bamboo_prism"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct BambooPrism {
    /// The part estimate.
    pub target: u32,
    /// The half side, a share.
    pub side: f64,
    /// Culm tops per face (N, S, E, W), shares of the top.
    pub culms: Vec<f64>,
    /// Each culm's cut.
    pub cuts: Vec<Cut>,
    /// Node ring spacing, studs.
    pub node: f64,
    /// Node ring height, studs.
    pub node_h: f64,
    /// Node ring lip proud of the slab-edge line, studs.
    pub node_lip: f64,
    /// The node rings' finish.
    pub node_finish: String,
    /// Vertical groove spacing, studs.
    pub groove: f64,
}

pub(super) fn bamboo_prism() -> BambooPrism {
    let cut = |anchor, steps, h| Cut { anchor, steps, h };
    BambooPrism {
        target: 930,
        side: 0.9,
        culms: vec![0.55, 0.85, 1.0, 0.7],
        cuts: vec![cut(2, 6, 150.0), cut(3, 5, 120.0), cut(2, 6, 180.0), cut(3, 5, 110.0)],
        node: 80.0,
        node_h: 8.0,
        node_lip: 3.0,
        node_finish: "Oak".to_owned(),
        groove: 24.0,
    }
}

/// How a limestone pier ends (a pier's `ending`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum PierEnding {
    /// A brush flick.
    Flick,
    /// A taper.
    Taper,
    /// Square.
    Square,
}

/// A leaning limestone pier (a `piers` entry).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Pier {
    /// The face, 1 to 4.
    pub face: u32,
    /// The place along the face, -1 to 1.
    pub at: f64,
    /// The width at the base, a share of the slot side.
    pub w: f64,
    /// The top, a share of the top.
    pub top: f64,
    /// The lean at the top, studs (out positive).
    pub lean: f64,
    /// The ending.
    pub ending: PierEnding,
}

/// Ink Stone's inkstone cap (`cap`), studs with `rim` a share.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct InkCap {
    /// Height.
    pub h: f64,
    /// Overhang.
    pub over: f64,
    /// The rim, a share.
    pub rim: f64,
    /// The well's depth.
    pub well: f64,
    /// The ink layer.
    pub ink: f64,
    /// The slot's width.
    pub slot: f64,
    /// The slot's face, 1 to 4.
    pub slot_face: u32,
}

/// WNW-mid's stone-and-ink house (`DESIGNS["ink_stone"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct InkStone {
    /// The part estimate.
    pub target: u32,
    /// The half side, a share.
    pub side: f64,
    /// The chamfer, a share.
    pub chamfer: f64,
    /// The top steps in from this share of the top.
    pub taper_from: f64,
    /// Steps.
    pub steps: u32,
    /// Each step's share.
    pub step_in: f64,
    /// Mullion spacing, studs.
    pub mullion: f64,
    /// The piers.
    pub piers: Vec<Pier>,
    /// A pier's depth, studs.
    pub pier_d: f64,
    /// A pier's stages.
    pub pier_stages: u32,
    /// The top stage's thickness, a share.
    pub pier_thin: f64,
    /// The dark gap between a pier's foot and the glass, studs.
    pub pier_gap: f64,
    /// Bronze tie spacing, studs.
    pub tie: f64,
    /// A tie's section, studs.
    pub tie_w: f64,
    /// A pier's end's height, studs.
    pub end_h: f64,
    /// The inkstone cap.
    pub cap: InkCap,
}

pub(super) fn ink_stone() -> InkStone {
    use PierEnding::{Flick, Square, Taper};
    let pier = |face, at, w, top, lean, ending| Pier {
        face,
        at,
        w,
        top,
        lean,
        ending,
    };
    InkStone {
        target: 1560,
        side: 0.84,
        chamfer: 0.14,
        taper_from: 0.8,
        steps: 3,
        step_in: 0.07,
        mullion: 16.0,
        piers: vec![
            pier(1, -0.86, 0.18, 0.84, 16.0, Flick),
            pier(1, 0.2, 0.12, 0.46, -5.0, Taper),
            pier(2, 0.8, 0.18, 0.72, 12.0, Square),
            pier(2, -0.35, 0.13, 0.6, 18.0, Flick),
            pier(3, 0.86, 0.14, 0.4, -5.0, Taper),
            pier(3, -0.1, 0.2, 0.9, 20.0, Flick),
            pier(4, -0.8, 0.16, 0.64, 10.0, Square),
            pier(4, 0.3, 0.12, 0.54, -4.0, Taper),
        ],
        pier_d: 16.0,
        pier_stages: 3,
        pier_thin: 0.4,
        pier_gap: 5.0,
        tie: 160.0,
        tie_w: 3.0,
        end_h: 40.0,
        cap: InkCap {
            h: 16.0,
            over: 4.0,
            rim: 0.2,
            well: 5.0,
            ink: 1.0,
            slot: 10.0,
            slot_face: 1,
        },
    }
}

/// A sky-forest break (a `breaks` entry).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Break {
    /// Its z, studs.
    pub z: f64,
    /// The open face, 1 to 4.
    pub face: u32,
}

/// Garden Breaks' bronze louvres (`louvre`), studs.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Louvre {
    /// Spacing.
    pub step: f64,
    /// Width.
    pub w: f64,
    /// Depth.
    pub d: f64,
}

/// Garden Breaks' crown (`crown`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct GardenCrown {
    /// Height, studs.
    pub h: f64,
    /// The core, a share.
    pub core: f64,
    /// Columns per side.
    pub cols: u32,
    /// Trees per side.
    pub trees: u32,
    /// Canopy sizes, studs.
    pub tree: [f64; 2],
    /// The roof, studs.
    pub roof: f64,
}

/// WSW-mid's three sky-forest breaks (`DESIGNS["garden_breaks"]`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct GardenBreaks {
    /// The part estimate.
    pub target: u32,
    /// The half side, a share.
    pub side: f64,
    /// The breaks.
    pub breaks: Vec<Break>,
    /// A break's height, studs.
    pub break_h: f64,
    /// The notch depth, a share of the side.
    pub notch: f64,
    /// The deck, studs.
    pub deck: f64,
    /// Columns along the open face.
    pub cols: u32,
    /// The columns' radius, studs.
    pub col_r: f64,
    /// Trees along the open face.
    pub trees: u32,
    /// Canopy sizes, studs.
    pub tree: [f64; 2],
    /// The louvres.
    pub louvre: Louvre,
    /// The crown.
    pub crown: GardenCrown,
}

pub(super) fn garden_breaks() -> GardenBreaks {
    GardenBreaks {
        target: 1080,
        side: 0.9,
        breaks: vec![
            Break { z: 200.0, face: 3 },
            Break { z: 520.0, face: 1 },
            Break { z: 840.0, face: 4 },
        ],
        break_h: 60.0,
        notch: 0.42,
        deck: 4.0,
        cols: 4,
        col_r: 3.0,
        trees: 3,
        tree: [26.0, 34.0],
        louvre: Louvre {
            step: 12.0,
            w: 1.0,
            d: 4.0,
        },
        crown: GardenCrown {
            h: 100.0,
            core: 0.4,
            cols: 3,
            trees: 3,
            tree: [22.0, 30.0],
            roof: 3.0,
        },
    }
}
