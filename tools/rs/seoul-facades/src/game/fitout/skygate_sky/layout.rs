//! The package's placement tables (fit-out plan section 4, `docs/detail-notes/64/fitout/skygate-sky/plan.md`, and its
//! sheet `park-skyfloor-legpark.svg`): one named constant per position, in the plan's own terms (tower-local x and z,
//! the study's frame), and the conversion into the park's own frame ([`local`]).
//!
//! **The park's frame** (`page::park_plan`'s FRAME): park-local (x, y, z) is (study x, -study z, study y - [`PY`]).
//! The tower's placement takes the study's (x, -z) into plan by a turn alone (`lower::Placement::vector`), so the
//! park's frame is a BuildingFrame Frame whose plate point (0, 0) stands on the tower's axis. The park's guards (study
//! z +/-108.2) run along its x; the plan's sheet draws the same axes (its y is the study's -z).

use crate::study::park::PY;

/// The SkyFloor stop's fit-out zones (plan section 7), each one element id's `zone`, fixed so the ids never move.
pub mod zone {
    /// The moon-viewing court on LegA's forecourt.
    pub const FORECOURT_A_NORTH: u32 = 0;
    /// The moon-viewing court on LegB's forecourt.
    pub const FORECOURT_B_NORTH: u32 = 1;
    /// The baduk court.
    pub const FORECOURT_A_SOUTH: u32 = 2;
    /// The tea court: the kiosk, the tea tables.
    pub const FORECOURT_B_SOUTH: u32 = 3;
    /// The forecourts' floor, totems, planters, seokdeung, downlights and bins.
    pub const FORECOURT_FLOOR: u32 = 4;
    /// The oak deck's loungers, umbrellas, side tables, seokdeung and bins.
    pub const DECK: u32 = 5;
    /// The core lobby.
    pub const CORE_LOBBY: u32 = 6;
}

/// The tea kiosk's element within its zone.
pub const KIOSK_ELEMENT: u32 = 0;
/// The kiosk's rows' source site under SKY GATE's builder: no html line is 0, so its tags are never a study piece's.
pub const KIOSK_SITE: u32 = 0;

/// The tea kiosk's footprint (plan section 4: "the kiosk at x 140 to 153, z -52 to -41"), study x0, z0, x1, z1.
pub const KIOSK_XZ: [f64; 4] = [140.0, -52.0, 153.0, -41.0];

/// The forecourt spine on LegB's side (plan section 4: "a forecourt spine x +/-113 to 125"), study x.
pub const SPINE_X: [f64; 2] = [113.0, 125.0];
/// The deck walk (plan section 4: "the deck walk z 74 to 86 across the deck"), study z.
pub const DECK_WALK_Z: [f64; 2] = [74.0, 86.0];
/// The garden walk's centre line, study x: the middle of the garden plan's walk beside the pool (its plan y 82 to 94,
/// at the study's scale, `study::park`), which the pool's landing opens off.
pub const GARDEN_WALK_X: f64 = 28.8;

/// One of plan section 4's pieces the tea attendant's route keeps clear of: its name and its footprint, study x0, z0,
/// x1, z1 (the sheet's squares about their centres).
pub type KeepOut = (&'static str, [f64; 4]);

/// Plan section 4's pieces beside the route (the forecourt spine on LegB's side, the deck walk, the tea court), each
/// footprint as the sheet draws it: the tea tables 9 square, the pyeongsang 10, the planters 2 by 4, the seokdeung 1.8
/// and the bins 2 square, the loungers' run and the lean rail.
pub const KEEP_OUTS: [KeepOut; 20] = [
    ("tea table", [130.5, -72.5, 139.5, -63.5]),
    ("tea table", [146.5, -72.5, 155.5, -63.5]),
    ("tea table", [130.5, -92.5, 139.5, -83.5]),
    ("tea table", [146.5, -92.5, 155.5, -83.5]),
    ("pyeongsang", [138.0, 37.0, 148.0, 47.0]),
    ("pyeongsang", [138.0, 61.0, 148.0, 71.0]),
    ("pyeongsang", [138.0, 85.0, 148.0, 95.0]),
    ("planter", [127.0, 30.0, 129.0, 34.0]),
    ("planter", [127.0, 98.0, 129.0, 102.0]),
    ("planter", [127.0, -34.0, 129.0, -30.0]),
    ("planter", [127.0, -102.0, 129.0, -98.0]),
    ("seokdeung", [129.1, 53.1, 130.9, 54.9]),
    ("seokdeung", [129.1, 77.1, 130.9, 78.9]),
    ("seokdeung", [129.1, -58.9, 130.9, -57.1]),
    ("seokdeung", [129.1, -78.9, 130.9, -77.1]),
    ("seokdeung", [104.1, 91.1, 105.9, 92.9]),
    ("seokdeung", [11.1, 89.1, 12.9, 90.9]),
    ("bin", [71.0, 89.0, 73.0, 91.0]),
    ("loungers", [78.3, 88.0, 102.7, 96.2]),
    ("lean rail", [128.0, -106.7, 156.0, -105.3]),
];

/// A study point's park-local (x, y, z).
pub fn local(p: [f64; 3]) -> [f64; 3] {
    [p[0], -p[2], p[1] - PY]
}

/// A study footprint (x0, z0, x1, z1) as a park-local rect (x0, y0, x1, y1).
pub fn local_rect(r: [f64; 4]) -> [f64; 4] {
    [r[0], -r[3], r[2], -r[1]]
}

/// A study z as a park-local y.
pub fn local_y(z: f64) -> f64 {
    -z
}

/// The middle of a span.
pub fn mid(s: [f64; 2]) -> f64 {
    (s[0] + s[1]) / 2.0
}
