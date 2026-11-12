//! GUST's four blocks (html lines 753 to 759, the study's `B`), their plan polygons and each block's levels (line
//! 763).

use crate::study::poly::{Poly, chamfer_rect};

/// One block's row in the study's `B` (html lines 754 to 757).
#[derive(Clone, Copy, Debug)]
pub(super) struct Block {
    /// Its width (`w`).
    pub w: f64,
    /// Its depth (`d`).
    pub d: f64,
    /// Its foot (`y0`).
    pub y0: f64,
    /// Its top (`y1`).
    pub y1: f64,
    /// Its turn, in degrees (`rot`).
    pub rot: f64,
    /// Floors per tier (`tf`).
    pub tf: f64,
    /// The blades' spacing (`sp`).
    pub sp: f64,
    /// The glass's recess behind the face (`rec`).
    pub rec: f64,
    /// The blades' width (`bw`).
    pub bw: f64,
    /// The corner screens' bitsal spacing (`ls`).
    pub ls: f64,
    /// Loggias in place of the core panel on the wide faces (`log`).
    pub log: bool,
    /// A plant band mid-way up (`mid`).
    pub mid: bool,
}

/// The junction storey's head: MOONLIGHT's two floors, 2,000 to 2,092; the top block stands on it (html lines 752 and
/// 757, `JT`).
pub(super) const JT: f64 = 2092.0;

/// The study's `B` (html lines 754 to 757), bottom up.
pub(super) const BLOCKS: [Block; 4] = [
    Block {
        w: 560.0,
        d: 430.0,
        y0: 0.0,
        y1: 680.0,
        rot: 0.0,
        tf: 12.0,
        sp: 17.0,
        rec: 18.0,
        bw: 2.4,
        ls: 15.0,
        log: false,
        mid: false,
    },
    Block {
        w: 530.0,
        d: 410.0,
        y0: 680.0,
        y1: 1340.0,
        rot: 30.0,
        tf: 11.0,
        sp: 15.0,
        rec: 15.0,
        bw: 2.0,
        ls: 13.0,
        log: false,
        mid: false,
    },
    Block {
        w: 495.0,
        d: 385.0,
        y0: 1340.0,
        y1: 2000.0,
        rot: 60.0,
        tf: 9.0,
        sp: 13.0,
        rec: 12.0,
        bw: 1.6,
        ls: 11.0,
        log: true,
        mid: false,
    },
    Block {
        w: 445.0,
        d: 340.0,
        y0: JT,
        y1: 3000.0,
        rot: 90.0,
        tf: 8.0,
        sp: 11.0,
        rec: 10.0,
        bw: 1.2,
        ls: 9.0,
        log: true,
        mid: true,
    },
];

/// The blocks' chamfer, a share of the shorter side (html line 759).
const CHAMFER_SHARE: f64 = 0.15;
/// The block the junction storey stands on (html line 760, `B[2]`; line 833, `k < 2` plants against the next block
/// and block 2 against the junction; line 838, `R3 = B[2].poly`).
pub(super) const JUNCTION_UNDER: usize = 2;
/// The junction storey's inset from that block's outline (html line 760, `offset(B[2].poly, -30)`).
pub(super) const JUNCTION_INSET: f64 = -30.0;
/// The top block: its slab, its crown and no green or terrace (html lines 763, 764, 816, 831 and 833, `k === 3` and
/// `k < 3`).
pub(super) const TOP_BLOCK: usize = 3;
/// The block the collar wraps, whose glass starts on the collar's top (html lines 763, `k === 0`, and 860, `B[0]`).
pub(super) const COLLAR_BLOCK: usize = 0;
/// The collar's top, where the first block's glass starts (html line 763, `k === 0 ? 130`).
const COLLAR_TOP: f64 = 130.0;
/// The top block's giwa slab over the junction roof, which its glass starts on (html lines 763 and 764, `b.y0 + 6`).
pub(super) const TOP_SLAB: f64 = 6.0;
/// The band's drop below the block's top (html line 763, `bandY = top - 30`).
const BAND_DROP: f64 = 30.0;
/// The plant band under the band: two floors (html lines 763, 814 and 818, `28`).
pub(super) const PLANT_BAND: f64 = 28.0;
/// The top block's plant band and crown attic under its band (html line 763, `k === 3 ? 56`).
const TOP_PLANT_DROP: f64 = 56.0;

/// A block with its plan polygon (`b.poly`, html line 759).
#[derive(Clone, Debug)]
pub(super) struct Planned {
    /// The block's row.
    pub b: Block,
    /// Its chamfered, turned outline.
    pub poly: Poly,
}

/// The study's `B` with each block's polygon (html line 759).
pub(super) fn plan() -> Vec<Planned> {
    BLOCKS
        .iter()
        .map(|b| Planned {
            b: *b,
            poly: chamfer_rect(b.w, b.d, CHAMFER_SHARE, b.rot),
        })
        .collect()
}

/// A block's levels (html line 763).
#[derive(Clone, Copy, Debug)]
pub(super) struct Levels {
    /// The glass's foot (`yb`).
    pub yb: f64,
    /// The block's top (`top`).
    pub top: f64,
    /// The band's level (`bandY`).
    pub band_y: f64,
    /// The plant band's foot (`plantY`).
    pub plant_y: f64,
}

/// Block `k`'s levels (html line 763).
pub(super) fn levels(b: &Block, k: usize) -> Levels {
    let yb = if k == COLLAR_BLOCK {
        COLLAR_TOP
    } else if k == TOP_BLOCK {
        b.y0 + TOP_SLAB
    } else {
        b.y0
    };
    let top = b.y1;
    let band_y = top - BAND_DROP;
    let plant_y = band_y - if k == TOP_BLOCK { TOP_PLANT_DROP } else { PLANT_BAND };
    Levels {
        yb,
        top,
        band_y,
        plant_y,
    }
}
