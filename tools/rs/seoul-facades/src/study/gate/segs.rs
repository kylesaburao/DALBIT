//! SKY GATE's outlines A and Bp (html line 1028) and its four segments, the study's `segs` (lines 1029 to 1034): the
//! lower block on A, the upper block on Bp, and Bp cut at the opening into the two legs.

use crate::names::Mat;
use crate::study::poly::{Poly, chamfer_rect, clip_x};

/// Outline A's width and depth (html line 1028, `chamferRect(565, 395, ...)`).
const A_W: f64 = 565.0;
const A_D: f64 = 395.0;
/// Outline Bp's width and depth (html line 1028, `chamferRect(540, 375, ...)`).
const BP_W: f64 = 540.0;
const BP_D: f64 = 375.0;
/// Both outlines' chamfer share (html line 1028).
const CHAMFER_SHARE: f64 = 0.15;
/// Both outlines' turn, in degrees (html line 1028).
const NO_ROT: f64 = 0.0;
/// Where the opening cuts Bp into the legs: x of the west leg's inner face (html line 1032, `clipX(Bp, -162.5, true)`)
/// and of the east leg's (line 1033, `clipX(Bp, 162.5, false)`).
const WEST_CUT: f64 = -162.5;
const EAST_CUT: f64 = 162.5;

/// The outline a segment stands on.
#[derive(Clone, Copy, Debug)]
pub(super) enum Outline {
    /// A (html line 1030).
    A,
    /// Bp (line 1031).
    Bp,
    /// Bp west of the opening (line 1032).
    WestLeg,
    /// Bp east of the opening (line 1033).
    EastLeg,
}

/// One segment's row in the study's `segs` (html lines 1030 to 1033).
#[derive(Clone, Copy, Debug)]
pub(super) struct Seg {
    /// Its outline (`poly`).
    pub outline: Outline,
    /// Its foot (`y0`).
    pub y0: f64,
    /// Its top (`y1`).
    pub y1: f64,
    /// The frames' member width (`m`).
    pub m: f64,
    /// The glass's recess behind the face (`rec`).
    pub rec: f64,
    /// The tteulsal's cell (`cell`).
    pub cell: f64,
    /// The frames' material (`fm`).
    pub fm: Mat,
    /// A plant band mid-way up (`mid`).
    pub mid: bool,
    /// A band at the top (`band`).
    pub band: bool,
    /// The chance of a loggia in an open frame (`log`).
    pub log: f64,
    /// The chance of a blank frame (`blank`).
    pub blank: f64,
    /// The first terrace's height over the foot (`ty`), on the legs only.
    pub ty: Option<f64>,
}

/// The study's `segs` (html lines 1030 to 1033), bottom up, west leg before east.
pub(super) const SEGS: [Seg; 4] = [
    Seg {
        outline: Outline::A,
        y0: 130.0,
        y1: 1000.0,
        m: 10.0,
        rec: 18.0,
        cell: 28.0,
        fm: Mat::Dark,
        mid: true,
        band: true,
        log: 0.0,
        blank: 0.3,
        ty: None,
    },
    Seg {
        outline: Outline::Bp,
        y0: 1000.0,
        y1: 1700.0,
        m: 7.5,
        rec: 14.0,
        cell: 20.0,
        fm: Mat::Dark,
        mid: false,
        band: true,
        log: 0.4,
        blank: 0.18,
        ty: None,
    },
    Seg {
        outline: Outline::WestLeg,
        y0: 1700.0,
        y1: 2560.0,
        m: 5.5,
        rec: 11.0,
        cell: 14.0,
        fm: Mat::Bronze,
        mid: true,
        band: false,
        log: 0.8,
        blank: 0.12,
        ty: Some(150.0),
    },
    Seg {
        outline: Outline::EastLeg,
        y0: 1700.0,
        y1: 2560.0,
        m: 5.5,
        rec: 11.0,
        cell: 14.0,
        fm: Mat::Bronze,
        mid: true,
        band: false,
        log: 0.8,
        blank: 0.12,
        ty: Some(255.0),
    },
];

/// The segment whose recess the collar takes (html line 1149, `collar(T, A, 'gate', segs[0].rec)`): the lower block.
pub(super) const COLLAR_SEG: usize = 0;
/// The segment the seal goes on (html line 1150, `segs[3]`): the east leg.
pub(super) const SEAL_SEG: usize = 3;

/// The outlines A and Bp (html line 1028) and each segment's polygon (its `poly`).
pub(super) struct Outlines {
    /// A: the lower block, and the collar's outline (line 1149).
    pub a: Poly,
    /// Bp: the upper block and the lintel (lines 1130 to 1148).
    pub bp: Poly,
    /// Each segment's polygon, in [`SEGS`]' order.
    pub segs: [Poly; 4],
}

impl Outlines {
    /// The outlines as the study makes them (html lines 1028 to 1033).
    pub fn new() -> Self {
        let a = chamfer_rect(A_W, A_D, CHAMFER_SHARE, NO_ROT);
        let bp = chamfer_rect(BP_W, BP_D, CHAMFER_SHARE, NO_ROT);
        let segs = SEGS.map(|s| match s.outline {
            Outline::A => a.clone(),
            Outline::Bp => bp.clone(),
            Outline::WestLeg => clip_x(&bp, WEST_CUT, true),
            Outline::EastLeg => clip_x(&bp, EAST_CUT, false),
        });
        Self { a, bp, segs }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::study::poly::{EdgeTag, edges};

    #[test]
    fn the_seal_segment_has_a_main_face() {
        // The seal (html line 1150) takes the seal segment's first main face with the greatest z normal.
        let outlines = Outlines::new();
        let faces = edges(&outlines.segs[SEAL_SEG]);
        assert!(faces.iter().any(|f| f.tag == EdgeTag::Main));
    }

    #[test]
    fn each_leg_has_one_inner_face_at_its_cut() {
        let outlines = Outlines::new();
        for (seg, cut) in [(2, WEST_CUT), (3, EAST_CUT)] {
            let inner: Vec<_> = edges(&outlines.segs[seg])
                .into_iter()
                .filter(|f| f.tag == EdgeTag::Inner)
                .collect();
            assert_eq!(inner.len(), 1, "segment {seg}");
            assert_eq!(inner[0].a[0], cut);
            assert_eq!(inner[0].b[0], cut);
        }
    }
}
