//! render_plan.py's ECLIPSE furniture and HWA lower's west nook and A1 lounge (lines 1724 to 1950): the high-tops
//! and their stools, the west nook, the A1 lounge pair, the standing tops, the banquettes and their tables, the
//! bar-lounge booths' radii, the sunken sofa lounge, the VIP rail tables, host stand and dance inlay, and the VIP
//! restroom door, champagne wall and photo wall.

use super::furniture::{CHAIR_W, HWA_PIECE_GAP, HWA_PLANTER, HWA_SCREEN_T, HWA_SHELF_D, SEAT_PITCH};
use super::hwa_extras::{CLUB_CHAIR_OFF, FACE_E, FACE_N, FACE_S, FACE_W};
use super::layout::{BANQUETTE_GAP, STAND_REACH};
use super::lazy;
use super::lower::{
    BAR_STOOL_SET, BOOTH, BOOTH_TABLE_HALF, CLUB_CHAIR_GAP, CLUB_CHAIR_HALF, CLUB_TABLE_HALF, INT_WALL, LOWER_WALL,
    PARTITION_T, SECURITY_PODIUM, SERVICE_FRONT, SERVICE_STOOL_PITCH, STOOL_HALF, VESTIBULE_WALL, VIP_BOOTH_X,
    VIP_BOOTH_Y, VIP_GAP, VIP_LEDGE, WEST_ROOM_X, WEST_ROOMS,
};
use super::settled::{
    CLEAR_AISLE, COL_R, DANCE, DJ_PLATFORM, GLASS_IN, INT_X, PARTITION_Y, PIT_DEPTH, PLATE, RING, SPEAK_DOOR,
    VESTIBULE, VIP_RAIL_Y,
};
use super::shapes::pitch_row;
use super::umbra::UMBRA_LAMP_S;
use super::wraps::{CLUB_COL_RINGS, CLUB_RING_KEEP, COL_A1, LEDGE_D};
use crate::num::{Float, Int, Num, ints};
use crate::py;

/// render_plan.py:1724 `CLUB_HIGHTOP_R`: a round counter-height top's radius.
pub const CLUB_HIGHTOP_R: Num = Float(1.5);
/// render_plan.py:1728 `club_hightop_steps`: stool yaws from the first, by stool count.
pub const CLUB_HIGHTOP_STEPS: [(i64, &[i64]); 3] = [(2, &[0, 180]), (3, &[0, 90, 270]), (4, &[0, 90, 180, 270])];
/// render_plan.py:1732 `CLUB_HIGHTOPS`: (x, y, stools, yaw) ECLIPSE's high-tops.
pub const CLUB_HIGHTOPS: [[Num; 4]; 6] = [
    ints([156, 92, 2, 0]),
    ints([156, 106, 2, 0]),
    ints([156, 120, 2, 0]),
    ints([158, 141, 4, 0]),
    [Float(218.5), Int(89), Int(2), FACE_W],
    [Float(218.5), Int(100), Int(2), FACE_W],
];
/// render_plan.py:1790 `WEST_NOOK_FLOAT`: a reading chair's back and side off the walls.
pub const WEST_NOOK_FLOAT: Num = Float(1.5);
/// render_plan.py:1829 `CLUB_BANQUETTE_SEAT`: ECLIPSE's low lounge seats' depth.
pub const CLUB_BANQUETTE_SEAT: Num = Float(2.5);
/// render_plan.py:1830 `CLUB_BANQUETTE_BACK`: their upholstered back.
pub const CLUB_BANQUETTE_BACK: Num = Int(1);
/// render_plan.py:1833 `LOUNGE_BOOTH_WRAP`: a bar-lounge banquette's wrap round its table (degrees).
pub const LOUNGE_BOOTH_WRAP: Num = Int(270);
/// render_plan.py:1835 `LOUNGE_BOOTH_SEATS`: Seat parts along the banquette.
pub const LOUNGE_BOOTH_SEATS: Num = Int(5);
/// render_plan.py:1836 `LOUNGE_BOOTH_TABLE_R`: the round low table's radius.
pub const LOUNGE_BOOTH_TABLE_R: Num = BOOTH_TABLE_HALF;
/// render_plan.py:1837 `LOUNGE_BOOTH_SEAT`: the booth's seat depth.
pub const LOUNGE_BOOTH_SEAT: Num = CLUB_BANQUETTE_SEAT;
/// render_plan.py:1838 `LOUNGE_BOOTH_BACK`: its upholstered back.
pub const LOUNGE_BOOTH_BACK: Num = CLUB_BANQUETTE_BACK;
/// render_plan.py:1845 `CLUB_COCKTAIL_R`: a low round cocktail table.
pub const CLUB_COCKTAIL_R: Num = Float(1.2);
/// render_plan.py:1911 `VIP_RAIL_TABLE_D`: the counter-height table inside the VIP rail's north run.
pub const VIP_RAIL_TABLE_D: Num = Int(2);
/// render_plan.py:1923 `VIP_DANCE_TILE`: the VIP dance inlay's lit tiles.
pub const VIP_DANCE_TILE: Num = Int(4);
/// render_plan.py:1925 `VIP_DANCE_TILES`: tiles across (x) and deep (y).
pub const VIP_DANCE_TILES: [Num; 2] = ints([4, 2]);

/// The stool yaws (from the first) for a high-top with `n` stools (`club_hightop_steps[n]`).
#[must_use]
pub fn hightop_steps(n: Num) -> Vec<Num> {
    CLUB_HIGHTOP_STEPS
        .iter()
        .find(|(k, _)| n == *k)
        .map(|(_, steps)| steps.iter().map(|&s| Int(s)).collect())
        .unwrap_or_default()
}

/// render_plan.py:1743 `hightop_stools`: the stool centres and the plan yaw each faces round one CLUB_HIGHTOPS entry.
#[must_use]
pub fn hightop_stools(top: &[Num; 4]) -> Vec<[Num; 3]> {
    let [x, y, n, yaw] = *top;
    hightop_steps(n)
        .into_iter()
        .map(|s| {
            let a = (yaw + s) % 360;
            let t = py::radians(a);
            [
                py::round_to(x - *CLUB_HIGHTOP_STOOL_OFF * py::sin(t), 2),
                py::round_to(y + *CLUB_HIGHTOP_STOOL_OFF * py::cos(t), 2),
                (a + FACE_S) % 360,
            ]
        })
        .collect()
}

/// render_plan.py:1863 `banquette_tables`: the cocktail tables' centres along a banquette run, BANQUETTE_GAP off its
/// seat front, one per CLUB_BANQUETTE_PITCH; a run shorter than the pitch takes one at its middle.
#[must_use]
pub fn banquette_tables(run: &[Num; 5]) -> Vec<[Num; 2]> {
    let [x0, y0, x1, y1, face] = *run;
    let along = if face == FACE_E || face == FACE_W {
        [y0, y1]
    } else {
        [x0, x1]
    };
    let mut cs = pitch_row(along[0], along[1], *CLUB_BANQUETTE_PITCH);
    if cs.is_empty() {
        cs.push(py::sum(along) / 2);
    }
    let off = BANQUETTE_GAP + CLUB_COCKTAIL_R;
    cs.into_iter()
        .map(|c| {
            if face == FACE_W {
                [py::round_to(x0 - off, 2), c]
            } else if face == FACE_E {
                [py::round_to(x1 + off, 2), c]
            } else if face == FACE_S {
                [c, py::round_to(y0 - off, 2)]
            } else {
                [c, py::round_to(y1 + off, 2)]
            }
        })
        .collect()
}

/// render_plan.py:1897 `sofa_group`: the three sofas (x0, y0, x1, y1, face) of a lounge group round its coffee table.
#[must_use]
pub fn sofa_group(g: &[Num; 2]) -> [[Num; 5]; 3] {
    let [cx, cy] = *g;
    let (h, d, y0) = (*CLUB_GROUP_W / 2, *CLUB_SOFA_D, CLUB_LOUNGE[1]);
    let ye = cy + CLUB_COFFEE_HALF[1];
    [
        [cx - h, y0, cx + h, y0 + d, FACE_N],
        [cx - h, y0 + d, cx - h + d, ye, FACE_E],
        [cx + h - d, y0 + d, cx + h, ye, FACE_W],
    ]
}

lazy! {
    /// render_plan.py:1725 `CLUB_HIGHTOP_STOOL_OFF`: a high-top's centre to a stool's centre.
    CLUB_HIGHTOP_STOOL_OFF: Num = py::round_to(CLUB_HIGHTOP_R + CLUB_CHAIR_GAP + STOOL_HALF, 2);
    /// render_plan.py:1727 `CLUB_HIGHTOP_REACH`: a high-top's centre to a stool's outer edge.
    CLUB_HIGHTOP_REACH: Num = py::round_to(*CLUB_HIGHTOP_STOOL_OFF + STOOL_HALF, 2);
    /// render_plan.py:1730 `club_north_y`: the north band's high-top row.
    CLUB_NORTH_Y: Num = DANCE[3] + LEDGE_D + CLEAR_AISLE + CLUB_HIGHTOP_R;
    /// render_plan.py:1771 `CLUB_HIGHTOP_STOOLS`: per top, (x, y, yaw faced) of each stool.
    CLUB_HIGHTOP_STOOLS: Vec<Vec<[Num; 3]>> = CLUB_HIGHTOPS.iter().map(hightop_stools).collect();
    /// render_plan.py:1777 `COL_A2`: column A2.
    COL_A2: [Num; 2] = [RING[0], RING[1]];
    /// render_plan.py:1778 `WEST_NOOK`: the pocket round A2.
    WEST_NOOK: [Num; 4] = [LOWER_WALL[1], WEST_ROOMS[1][1], WEST_ROOM_X - HWA_SCREEN_T, WEST_ROOMS[2][0]];
    /// render_plan.py:1780 `WEST_NOOK_LEDGES`: (cx, cy, r0, r1, a0, a1) A2's drink ledges.
    WEST_NOOK_LEDGES: [[Num; 6]; 2] = [
        [COL_A2[0], COL_A2[1], COL_R, COL_R + LEDGE_D, Int(-30), Int(30)],
        [COL_A2[0], COL_A2[1], COL_R, COL_R + LEDGE_D, Int(150), Int(210)],
    ];
    /// render_plan.py:1785 `WEST_NOOK_TABLES`: the two standing high-tops.
    WEST_NOOK_TABLES: Vec<[Num; 2]> = [
        WEST_NOOK[0] + HWA_PIECE_GAP + CLUB_HIGHTOP_R,
        WEST_NOOK[2] - HWA_PIECE_GAP - CLUB_HIGHTOP_R,
    ]
    .map(|x| {
        [
            py::round_to(x, 2),
            py::round_to(WEST_NOOK[1] + HWA_SHELF_D + HWA_PIECE_GAP + CLUB_HIGHTOP_R, 2),
        ]
    })
    .to_vec();
    /// render_plan.py:1794 `WEST_NOOK_CHAIRS`: (x, y, facing) the reading chairs.
    WEST_NOOK_CHAIRS: Vec<[Num; 3]> = [
        WEST_NOOK[0] + WEST_NOOK_FLOAT + CLUB_CHAIR_HALF,
        WEST_NOOK[2] - WEST_NOOK_FLOAT - CLUB_CHAIR_HALF,
    ]
    .map(|x| {
        [
            py::round_to(x, 2),
            py::round_to(WEST_NOOK[3] - WEST_NOOK_FLOAT - CLUB_CHAIR_HALF, 2),
            Int(270),
        ]
    })
    .to_vec();
    /// render_plan.py:1798 `WEST_NOOK_SIDE_R`: a reading chair's round side table.
    WEST_NOOK_SIDE_R: Num = CHAIR_W / 2;
    /// render_plan.py:1799 `WEST_NOOK_SIDES`: each chair's side table, on its A2 side.
    WEST_NOOK_SIDES: Vec<[Num; 2]> = WEST_NOOK_CHAIRS
        .iter()
        .zip([Int(1), Int(-1)])
        .map(|(c, s)| {
            [
                py::round_to(c[0] + s * (CLUB_CHAIR_HALF + CLUB_CHAIR_GAP + *WEST_NOOK_SIDE_R), 2),
                py::round_to(WEST_NOOK[3] - WEST_NOOK_FLOAT - *WEST_NOOK_SIDE_R, 2),
            ]
        })
        .collect();
    /// render_plan.py:1803 `WEST_NOOK_SHELVES`: (x0, y0, x1, y1, facing) library shelving on the south room wall.
    WEST_NOOK_SHELVES: [[Num; 5]; 1] = [[
        py::round_to(WEST_NOOK_TABLES[0][0] + CLUB_HIGHTOP_R + STAND_REACH, 2),
        WEST_NOOK[1],
        py::round_to(WEST_NOOK_TABLES[1][0] - CLUB_HIGHTOP_R - STAND_REACH, 2),
        WEST_NOOK[1] + HWA_SHELF_D,
        Int(90),
    ]];
    /// render_plan.py:1808 `WEST_NOOK_PANEL`: (x, y, facing) its art panel.
    WEST_NOOK_PANEL: [Num; 3] = [COL_A2[0] + COL_R, COL_A2[1], Int(0)];
    /// render_plan.py:1814 `_a1y`: the A1 lounge's south chair's centre (y).
    _A1Y: Num = LOWER_WALL[1] + HWA_PLANTER + HWA_PIECE_GAP + CLUB_CHAIR_HALF;
    /// render_plan.py:1815 `_a1x`: its chairs' centre (x).
    _A1X: Num = COL_A1[0] + COL_R + LEDGE_D + CLEAR_AISLE + CLUB_CHAIR_HALF;
    /// render_plan.py:1816 `A1_LOUNGE_CHAIRS`: (x, y, facing) south, north.
    A1_LOUNGE_CHAIRS: [[Num; 3]; 2] = [[*_A1X, *_A1Y, Int(90)], [*_A1X, *_A1Y + 2 * *CLUB_CHAIR_OFF, Int(270)]];
    /// render_plan.py:1817 `A1_LOUNGE_TABLE`: the low table's centre.
    A1_LOUNGE_TABLE: [Num; 2] = [*_A1X, *_A1Y + *CLUB_CHAIR_OFF];
    /// render_plan.py:1818 `_a1l`: the floor lamp's base corner.
    _A1L: [Num; 2] = [*_A1X + CLUB_TABLE_HALF + CLUB_CHAIR_GAP, A1_LOUNGE_TABLE[1] - UMBRA_LAMP_S / 2];
    /// render_plan.py:1819 `A1_LOUNGE_LAMP`: (x0, y0, x1, y1) the floor lamp's base.
    A1_LOUNGE_LAMP: [Num; 4] =
        [_A1L[0], _A1L[1], _A1L[0] + UMBRA_LAMP_S, _A1L[1] + UMBRA_LAMP_S].map(|c| py::round_to(c, 2));
    /// render_plan.py:1821 `CLUB_STANDING_TOPS`: the north band's standing high-tops.
    CLUB_STANDING_TOPS: [[Num; 2]; 3] =
        [[Int(176), *CLUB_NORTH_Y], [Int(185), *CLUB_NORTH_Y], [Float(203.5), *CLUB_NORTH_Y]];
    /// render_plan.py:1831 `CLUB_BANQUETTE_D`: a banquette's seat and back.
    CLUB_BANQUETTE_D: Num = CLUB_BANQUETTE_SEAT + CLUB_BANQUETTE_BACK;
    /// render_plan.py:1839 `LOUNGE_BOOTH_FRONT_R`: a booth table's centre to the seat front.
    LOUNGE_BOOTH_FRONT_R: Num = LOUNGE_BOOTH_TABLE_R + BANQUETTE_GAP;
    /// render_plan.py:1840 `LOUNGE_BOOTH_SEAT_R`: to each Seat part's centre.
    LOUNGE_BOOTH_SEAT_R: Num = *LOUNGE_BOOTH_FRONT_R + LOUNGE_BOOTH_SEAT / 2;
    /// render_plan.py:1841 `LOUNGE_BOOTH_R`: to the back's outer face, the booth's footprint radius.
    LOUNGE_BOOTH_R: Num = *LOUNGE_BOOTH_FRONT_R + LOUNGE_BOOTH_SEAT + LOUNGE_BOOTH_BACK;
    /// render_plan.py:1846 `CLUB_BANQUETTE_PITCH`: one cocktail table per two seats.
    CLUB_BANQUETTE_PITCH: Num = 2 * SEAT_PITCH;
    /// render_plan.py:1847 `club_e`: the club's east and north tinted glass line.
    CLUB_E: Num = PLATE - GLASS_IN;
    /// render_plan.py:1848 `CLUB_BANQUETTES`: (x0, y0, x1, y1, face) ECLIPSE's banquette runs.
    CLUB_BANQUETTES: [[Num; 5]; 4] = [
        [*CLUB_E - *CLUB_BANQUETTE_D, PARTITION_Y + PARTITION_T, *CLUB_E, Int(110), FACE_W],
        [*CLUB_E - *CLUB_BANQUETTE_D, Int(130), *CLUB_E, DJ_PLATFORM[1], FACE_W],
        [*CLUB_E - *CLUB_BANQUETTE_D, DJ_PLATFORM[3], *CLUB_E, Int(206), FACE_W],
        [
            INT_X + INT_WALL,
            VESTIBULE[3],
            INT_X + INT_WALL + *CLUB_BANQUETTE_D,
            VESTIBULE[3] + CLEAR_AISLE,
            FACE_E,
        ],
    ];
    /// render_plan.py:1879 `CLUB_BANQUETTE_TABLES`: per run, its cocktail tables.
    CLUB_BANQUETTE_TABLES: Vec<Vec<[Num; 2]>> = CLUB_BANQUETTES.iter().map(banquette_tables).collect();
    /// render_plan.py:1880 `CLUB_BANQUETTE_SEATS`: seats per run, to the nearest whole seat.
    CLUB_BANQUETTE_SEATS: Vec<Num> =
        CLUB_BANQUETTES.iter().map(|r| py::round(py::max(r[2] - r[0], r[3] - r[1]) / SEAT_PITCH)).collect();
    /// render_plan.py:1882 `CLUB_LOUNGE_DROP`: the sunken sofa lounge's drop.
    CLUB_LOUNGE_DROP: Num = PIT_DEPTH / 2;
    /// render_plan.py:1883 `CLUB_LOUNGE`: the sunken sofa lounge along the north glass.
    CLUB_LOUNGE: [Num; 4] = [
        py::ceil(*SERVICE_FRONT + BAR_STOOL_SET + STOOL_HALF + CLEAR_AISLE),
        *CLUB_NORTH_Y + CLUB_HIGHTOP_R + CLEAR_AISLE,
        CLUB_COL_RINGS[CLUB_COL_RINGS.len() - 1][0] - *CLUB_RING_KEEP,
        *CLUB_E,
    ];
    /// render_plan.py:1887 `CLUB_COFFEE_HALF`: the lit coffee table's half sides.
    CLUB_COFFEE_HALF: [Num; 2] = [SEAT_PITCH - BANQUETTE_GAP, Float(1.5)];
    /// render_plan.py:1889 `CLUB_SOFA_D`: the lounge sofas' seat and back.
    CLUB_SOFA_D: Num = *CLUB_BANQUETTE_D;
    /// render_plan.py:1890 `club_group_w`: a sofa group's width.
    CLUB_GROUP_W: Num = 2 * (CLUB_COFFEE_HALF[0] + BANQUETTE_GAP + *CLUB_SOFA_D);
    /// render_plan.py:1891 `CLUB_SOFA_GROUPS`: the coffee tables' centres, one U of sofas at each end.
    CLUB_SOFA_GROUPS: [[Num; 2]; 2] = [CLUB_LOUNGE[0] + *CLUB_GROUP_W / 2, CLUB_LOUNGE[2] - *CLUB_GROUP_W / 2]
        .map(|x| [x, CLUB_LOUNGE[1] + *CLUB_SOFA_D + BANQUETTE_GAP + CLUB_COFFEE_HALF[1]]);
    /// render_plan.py:1907 `CLUB_SOFAS`: (x0, y0, x1, y1, face), three per group.
    CLUB_SOFAS: Vec<[Num; 5]> = CLUB_SOFA_GROUPS.iter().flat_map(sofa_group).collect();
    /// render_plan.py:1908 `CLUB_SOFA_SEATS`: seats per sofa, to the nearest whole seat.
    CLUB_SOFA_SEATS: Vec<Num> = CLUB_SOFAS
        .iter()
        .map(|s| {
            let ends = if s[4] == FACE_N { 2 * *CLUB_SOFA_D } else { Int(0) };
            py::round(py::max(s[2] - s[0] - ends, s[3] - s[1]) / SEAT_PITCH)
        })
        .collect();
    /// render_plan.py:1912 `VIP_HOST_STAND`: the host stand at the VIP gap's east jamb.
    VIP_HOST_STAND: [Num; 4] = [
        VIP_GAP[1],
        VIP_RAIL_Y - (SECURITY_PODIUM[3] - SECURITY_PODIUM[1]),
        VIP_GAP[1] + SECURITY_PODIUM[2] - SECURITY_PODIUM[0],
        VIP_RAIL_Y,
    ];
    /// render_plan.py:1915 `VIP_RAIL_TABLE`: the counter-height tables both sides of the VIP gap.
    VIP_RAIL_TABLE: [[Num; 4]; 2] = [
        [VIP_LEDGE[0], VIP_RAIL_Y - VIP_RAIL_TABLE_D, VIP_GAP[0], VIP_RAIL_Y],
        [
            VIP_HOST_STAND[2],
            VIP_RAIL_Y - VIP_RAIL_TABLE_D,
            py::min(VIP_LEDGE[2], CLUB_COL_RINGS[0][0] - *CLUB_RING_KEEP),
            VIP_RAIL_Y,
        ],
    ];
    /// render_plan.py:1920 `VIP_RAIL_STOOL_Y`: the VIP rail tables' stools (y).
    VIP_RAIL_STOOL_Y: Num = VIP_RAIL_Y - VIP_RAIL_TABLE_D - BAR_STOOL_SET;
    /// render_plan.py:1921 `VIP_RAIL_STOOLS`: (x) per table.
    VIP_RAIL_STOOLS: Vec<Vec<Num>> = VIP_RAIL_TABLE.iter().map(|t| pitch_row(t[0], t[2], SERVICE_STOOL_PITCH)).collect();
    /// render_plan.py:1927 `vip_dance_c`: the VIP's open floor's middle.
    VIP_DANCE_C: [Num; 2] = [
        (VIP_LEDGE[0] + VIP_LEDGE[2]) / 2,
        py::round((*VIP_BOOTH_Y + BOOTH + *VIP_RAIL_STOOL_Y - STOOL_HALF) / 2),
    ];
    /// render_plan.py:1931 `CLUB_VIP_DANCE`: the VIP dance inlay.
    CLUB_VIP_DANCE: [Num; 4] = [
        VIP_DANCE_C[0] - VIP_DANCE_TILES[0] * VIP_DANCE_TILE / 2,
        VIP_DANCE_C[1] - VIP_DANCE_TILES[1] * VIP_DANCE_TILE / 2,
        VIP_DANCE_C[0] + VIP_DANCE_TILES[0] * VIP_DANCE_TILE / 2,
        VIP_DANCE_C[1] + VIP_DANCE_TILES[1] * VIP_DANCE_TILE / 2,
    ];
    /// render_plan.py:1938 `CLUB_VIP_DANCE_SPOTS`: the dancers' spots, west to east, south row first.
    CLUB_VIP_DANCE_SPOTS: Vec<[Num; 2]> = py::upto(VIP_DANCE_TILES[1])
        .into_iter()
        .flat_map(|j| {
            py::upto(VIP_DANCE_TILES[0]).into_iter().map(move |i| {
                [CLUB_VIP_DANCE[0] + (i + 0.5) * VIP_DANCE_TILE, CLUB_VIP_DANCE[1] + (j + 0.5) * VIP_DANCE_TILE]
            })
        })
        .collect();
    /// render_plan.py:1942 `VIP_RESTROOM_DOOR`: (x range) the decor door in the partition west of the booths.
    VIP_RESTROOM_DOOR: [Num; 2] = [
        (VIP_LEDGE[0] + VIP_BOOTH_X[0]) / 2 - (SPEAK_DOOR[1] - SPEAK_DOOR[0]) / 2,
        (VIP_LEDGE[0] + VIP_BOOTH_X[0]) / 2 + (SPEAK_DOOR[1] - SPEAK_DOOR[0]) / 2,
    ];
    /// render_plan.py:1946 `VIP_CHAMPAGNE_WALL`: (x range) lit, behind and above the booths.
    VIP_CHAMPAGNE_WALL: [Num; 2] = [VIP_BOOTH_X[0], VIP_BOOTH_X[VIP_BOOTH_X.len() - 1] + BOOTH];
    /// render_plan.py:1948 `PHOTO_WALL`: (x0, x1, face) the lit ECLIPSE wordmark in the vestibule.
    PHOTO_WALL: [Num; 3] = [SECURITY_PODIUM[2] + 1, VESTIBULE[2] - VESTIBULE_WALL, FACE_N];
}

#[cfg(test)]
mod tests {
    use super::*;

    /// render_plan.py:1843's assert: the bar-lounge banquette holds its seats at a grill-table seat pitch.
    #[test]
    fn the_lounge_banquette_holds_its_seats() {
        assert!(py::radians(LOUNGE_BOOTH_WRAP) * LOUNGE_BOOTH_SEAT_R.f() >= (LOUNGE_BOOTH_SEATS * SEAT_PITCH).f());
    }
}
