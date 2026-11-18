//! render_plan.py's ECLIPSE door and ledges, HWA lower's column wraps, tea alcove and art screen, and the pit's
//! ledges (lines 1574 to 1709).

use super::furniture::{
    BYEONGPUNG_D, CHAIR_DEPTH, CHAIR_GAP, HWA_PIECE_GAP, HWA_PLANTER, SEAT_PITCH, TABLE_DEPTH_SMALL,
};
use super::hwa_extras::{FACE_E, FACE_S};
use super::hwa_seating::{FLOOR_CUSHION, PIT_RAILS};
use super::lazy;
use super::levels::STAIR_RISER;
use super::lower::{INT_WALL, PARTITION_T};
use super::settled::{
    CLEAR_AISLE, CLEAR_PRIMARY, CLUB_DOOR, COL_R, COLS, CORE, CROSS, CROSS_ARM, CROSS_SPAN, DANCE, FLIGHT_W, INT_X,
    PARTITION_Y, RING, SHAFT, SPEAK_DOOR, VESTIBULE, VOID,
};
use crate::num::{Float, Int, Num};
use crate::py;

/// render_plan.py:1574 `DOOR_LEAF_T`: a door leaf's thickness (the build's Kit.Detail.LEAF_T).
pub const DOOR_LEAF_T: Num = Float(0.4);
/// render_plan.py:1578 `CLUB_PLAQUE_W`: the backlit ECLIPSE plaque beside the flush door.
pub const CLUB_PLAQUE_W: Num = Int(2);
/// render_plan.py:1579 `CLUB_PLAQUE_GAP`: door jamb to the plaque.
pub const CLUB_PLAQUE_GAP: Num = Int(1);
/// render_plan.py:1582 `LEDGE_D`: the leaning ledges' depth.
pub const LEDGE_D: Num = Int(1);
/// render_plan.py:1584 `LEDGE_FOOT_SET`: rail line or wall face to the foot rail's centre.
pub const LEDGE_FOOT_SET: Num = Float(0.7);
/// render_plan.py:1597 `COL_BENCH_SEAT`: a wrap bench's seat depth.
pub const COL_BENCH_SEAT: Num = CHAIR_DEPTH;
/// render_plan.py:1598 `COL_BENCH_BACK`: its back, a charcoal pad on the column.
pub const COL_BENCH_BACK: Num = Float(0.5);
/// render_plan.py:1603 `A1_BENCH_A0`: where A1's bench starts (degrees).
pub const A1_BENCH_A0: Num = Int(30);
/// render_plan.py:1630 `COL_CROSS_BENCH_SET`: a B2 bench leg stops this short of its arm's end.
pub const COL_CROSS_BENCH_SET: Num = HWA_PIECE_GAP;
/// render_plan.py:1666 `TEA_ALCOVE_RISE`: the tea alcove's riser.
pub const TEA_ALCOVE_RISE: Num = STAIR_RISER;

/// The four inside corners of the cross, as (x sign, y sign).
const CROSS_CORNERS: [[i64; 2]; 4] = [[1, 1], [-1, 1], [-1, -1], [1, -1]];

/// render_plan.py:1681 `pit_ledges`: the PIT_RAILS segments that carry a leaning ledge: the west runs, stopped half
/// a primary route past the vestibule's corners, and the north runs, stopped CLEAR_AISLE from C3's ring.
#[must_use]
pub fn pit_ledges() -> Vec<[Num; 4]> {
    let [px0, _py0, _px1, py1] = DANCE;
    let (lo, hi) = (VESTIBULE[1] - CLEAR_PRIMARY / 2, VESTIBULE[3] + CLEAR_PRIMARY / 2);
    let mut north = CLUB_COL_RINGS.first().copied().unwrap_or_default();
    for c in CLUB_COL_RINGS.iter().skip(1) {
        if c[1] > north[1] {
            north = *c;
        }
    }
    let [rx, ry] = north;
    let stop = py::floor(rx - py::sqrt(py::pow(*CLUB_RING_KEEP, Int(2)) - py::pow(ry - py1 - LEDGE_D, Int(2))));
    let mut out = Vec::new();
    for &[x0, y0, x1, y1] in PIT_RAILS.iter() {
        if x0 == x1 && x1 == px0 {
            for (a, b) in [(y0, py::min(y1, lo)), (py::max(y0, hi), y1)] {
                if b > a {
                    out.push([x0, a, x1, b]);
                }
            }
        } else if y0 == y1 && y1 == py1 {
            out.push([x0, y0, py::min(x1, stop), y1]);
        }
    }
    out
}

lazy! {
    /// render_plan.py:1576 `CLUB_DOOR_LEAF`: the flush door parked open flat on the HWA face.
    CLUB_DOOR_LEAF: [Num; 4] = [INT_X - DOOR_LEAF_T, CLUB_DOOR[1], INT_X, 2 * CLUB_DOOR[1] - CLUB_DOOR[0]];
    /// render_plan.py:1580 `CLUB_DOOR_PLAQUE`: (y range) the plaque south of the door.
    CLUB_DOOR_PLAQUE: [Num; 2] = [CLUB_DOOR[0] - CLUB_PLAQUE_GAP - CLUB_PLAQUE_W, CLUB_DOOR[0] - CLUB_PLAQUE_GAP];
    /// render_plan.py:1586 `CLUB_COL_RINGS`: C2 and C3, the columns standing in ECLIPSE.
    CLUB_COL_RINGS: Vec<[Num; 2]> = COLS.iter().filter(|&&[x, y]| x > INT_X && y > PARTITION_Y).copied().collect();
    /// render_plan.py:1588 `CLUB_COL_RING_R`: a drink-ledge ring's outer radius.
    CLUB_COL_RING_R: Num = COL_R + LEDGE_D;
    /// render_plan.py:1590 `club_ring_keep`: a ring's centre to the nearest furniture.
    CLUB_RING_KEEP: Num = *CLUB_COL_RING_R + CLEAR_AISLE;
    /// render_plan.py:1600 `COL_BENCH_D`: the column's face to a wrap bench's front.
    COL_BENCH_D: Num = COL_BENCH_BACK + COL_BENCH_SEAT;
    /// render_plan.py:1601 `COL_A1`: column A1.
    COL_A1: [Num; 2] = [RING[0], RING[0]];
    /// render_plan.py:1602 `COL_B1`: column B1.
    COL_B1: [Num; 2] = [RING[1], RING[0]];
    /// render_plan.py:1607 `COL_BENCH_ARCS`: (cx, cy, r0, r1, a0, a1) the wrap benches' annular sectors.
    COL_BENCH_ARCS: [[Num; 6]; 3] = [
        [COL_A1[0], COL_A1[1], COL_R, COL_R + *COL_BENCH_D, A1_BENCH_A0, Int(135)],
        [COL_B1[0], COL_B1[1], COL_R, COL_R + *COL_BENCH_D, Int(5), Int(55)],
        [COL_B1[0], COL_B1[1], COL_R, COL_R + *COL_BENCH_D, Int(110), Int(135)],
    ];
    /// render_plan.py:1616 `COL_LEDGE_ARCS`: (cx, cy, r0, r1, a0, a1) the columns' drink ledges.
    COL_LEDGE_ARCS: [[Num; 6]; 3] = [
        [COL_A1[0], COL_A1[1], COL_R, COL_R + LEDGE_D, Int(135), Int(315)],
        [COL_B1[0], COL_B1[1], COL_R, COL_R + LEDGE_D, Int(210), Int(315)],
        [COL_A1[0], COL_A1[1], COL_R, COL_R + LEDGE_D, Int(-45), A1_BENCH_A0],
    ];
    /// render_plan.py:1628 `_ca`: the cross's half arm.
    _CA: Num = *CROSS_ARM / 2;
    /// render_plan.py:1628 `_cs`: the cross's half span.
    _CS: Num = CROSS_SPAN / 2;
    /// render_plan.py:1629 `_cd`: the half arm plus a wrap bench.
    _CD: Num = *_CA + *COL_BENCH_D;
    /// render_plan.py:1633 `_ce`: a bench leg's end.
    _CE: Num = *_CS - COL_CROSS_BENCH_SET;
    /// render_plan.py:1634 `COL_CROSS_BENCHES`: (x0, y0, x1, y1, facing) B2's L benches, one in each inside corner.
    COL_CROSS_BENCHES: Vec<[Num; 5]> = CROSS_CORNERS
        .iter()
        .flat_map(|&[sx, sy]| {
            let (ca, cd, ce) = (*_CA, *_CD, *_CE);
            let (x, y) = (CROSS[0], CROSS[1]);
            [
                [
                    py::min(x + sx * cd, x + sx * ce),
                    py::min(y + sy * ca, y + sy * cd),
                    py::max(x + sx * cd, x + sx * ce),
                    py::max(y + sy * ca, y + sy * cd),
                    if sy > 0 { Int(90) } else { Int(270) },
                ],
                [
                    py::min(x + sx * ca, x + sx * cd),
                    py::min(y + sy * cd, y + sy * ce),
                    py::max(x + sx * ca, x + sx * cd),
                    py::max(y + sy * cd, y + sy * ce),
                    if sx > 0 { Int(0) } else { Int(180) },
                ],
            ]
        })
        .collect();
    /// render_plan.py:1645 `COL_CROSS_CORNERS`: the walnut corner blocks where an L's legs meet.
    COL_CROSS_CORNERS: Vec<[Num; 4]> = CROSS_CORNERS
        .iter()
        .map(|&[sx, sy]| {
            let (ca, cd) = (*_CA, *_CD);
            let (x, y) = (CROSS[0], CROSS[1]);
            [
                py::min(x + sx * ca, x + sx * cd),
                py::min(y + sy * ca, y + sy * cd),
                py::max(x + sx * ca, x + sx * cd),
                py::max(y + sy * ca, y + sy * cd),
            ]
        })
        .collect();
    /// render_plan.py:1649 `COL_CROSS_LEDGES`: B2's drink ledge on its north arm's end.
    COL_CROSS_LEDGES: [[Num; 5]; 1] = [[CROSS[0] - *_CA, CROSS[1] + *_CS, CROSS[0] + *_CA, CROSS[1] + *_CS + LEDGE_D, Int(90)]];
    /// render_plan.py:1652 `COL_ART_PANELS`: (x, y, facing) each hanging art panel's anchor on its column's face.
    COL_ART_PANELS: Vec<[Num; 3]> = [Int(0), Int(90), Int(180), Int(270)]
        .into_iter()
        .map(|a| [CROSS[0] + *_CS * py::cos(py::radians(a)), CROSS[1] + *_CS * py::sin(py::radians(a)), a])
        .chain([(*COL_A1, Int(15)), (*COL_A1, Int(75)), (*COL_B1, Int(30)), (*COL_B1, Int(165))].map(|(c, a)| {
            [c[0] + COL_R * py::cos(py::radians(a)), c[1] + COL_R * py::sin(py::radians(a)), a]
        }))
        .map(|p| p.map(|c| py::round_to(c, 2)))
        .collect();
    /// render_plan.py:1665 `TEA_ALCOVE`: the tea alcove's raised floor under the landing.
    TEA_ALCOVE: [Num; 4] = [SHAFT[0], VOID[1], FLIGHT_W[1][1], SHAFT[1] - HWA_PLANTER];
    /// render_plan.py:1667 `_tm`: the alcove's middle.
    _TM: [Num; 2] = [(TEA_ALCOVE[0] + TEA_ALCOVE[2]) / 2, (TEA_ALCOVE[1] + TEA_ALCOVE[3]) / 2];
    /// render_plan.py:1668 `TEA_SOBAN`: the low tea table.
    TEA_SOBAN: [Num; 4] = [
        _TM[0] - TABLE_DEPTH_SMALL / 2,
        _TM[1] - SEAT_PITCH,
        _TM[0] + TABLE_DEPTH_SMALL / 2,
        _TM[1] + SEAT_PITCH,
    ];
    /// render_plan.py:1671 `TEA_CUSHIONS`: (x, y, facing) the floor cushions round it.
    TEA_CUSHIONS: Vec<[Num; 3]> = [Int(-1), Int(1)]
        .into_iter()
        .flat_map(|s| {
            [Int(-1), Int(1)].map(|t| {
                [
                    _TM[0] + s * (TABLE_DEPTH_SMALL / 2 + CHAIR_GAP + FLOOR_CUSHION / 2),
                    _TM[1] + t * SEAT_PITCH / 2,
                    if s < 0 { Int(0) } else { Int(180) },
                ]
            })
        })
        .collect();
    /// render_plan.py:1677 `ART_SCREEN`: the art screen's zigzag footprint.
    ART_SCREEN: [Num; 4] = [
        FLIGHT_W[1][0],
        CORE[1] - HWA_PIECE_GAP - BYEONGPUNG_D,
        FLIGHT_W[1][1],
        CORE[1] - HWA_PIECE_GAP,
    ];
    /// render_plan.py:1701 `PIT_LEDGES`: the pit rail runs that carry a leaning ledge.
    PIT_LEDGES: Vec<[Num; 4]> = pit_ledges();
    /// render_plan.py:1702 `CLUB_WALL_LEDGES`: (x0, y0, x1, y1, face) wall lines carrying a leaning ledge.
    CLUB_WALL_LEDGES: [[Num; 5]; 2] = [
        [
            INT_X + INT_WALL,
            PARTITION_Y + PARTITION_T + SPEAK_DOOR[1] - SPEAK_DOOR[0],
            INT_X + INT_WALL,
            VESTIBULE[1],
            FACE_E,
        ],
        [INT_X + INT_WALL + LEDGE_D, VESTIBULE[1], VESTIBULE[2], VESTIBULE[1], FACE_S],
    ];
}
