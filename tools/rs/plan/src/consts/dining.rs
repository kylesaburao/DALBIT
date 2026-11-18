//! render_plan.py's 5c3 main-floor dining as data (lines 2265 to 2411): grill tables, booths, benches, window ledges,
//! the floor-seating platform and the service stations, one group per zone.

use super::core_kitchen::KITCHEN;
use super::furniture::{HWA_PIECE_GAP, ROOM_SIDEBOARD_D, SEAT_PITCH, TABLE_DEPTH, TABLE_DEPTH_SMALL};
use super::hwa_extras::{FACE_E, FACE_N, FACE_S, FACE_W};
use super::layout::{
    BANQUETTE, BANQUETTE_DEPTH, BANQUETTE_GAP, BANQUETTE_TABLE_X, BANQUETTE_TABLE_Y, CORE_SIDE_TABLE_X, DJ_SPEAKERS,
    SOUTH_TABLE_X, SOUTH_TABLE_Y,
};
use super::lazy;
use super::lower::{COMMUNAL_STOOL_SET, STOOL_HALF, STOOL_PITCH};
use super::settled::{CHANNELS, CLEAR_COLUMN, COL_R, COLS, CORE, GLASS_IN, INT_X, PLATE, PORTAL_X1};
use super::shapes::pitch_row;
use super::wraps::LEDGE_D;
use crate::num::{Float, Int, Num, ints};
use crate::py;

/// render_plan.py:2265 `SIDES_BOTH`: a table chaired on both long sides.
pub const SIDES_BOTH: Num = Int(3);
/// render_plan.py:2265 `SIDES_HIGH`: on its +y side only (+x when turned).
pub const SIDES_HIGH: Num = Int(2);
/// render_plan.py:2265 `SIDES_LOW`: on its -y side only (-x); a bench seats the other side.
pub const SIDES_LOW: Num = Int(1);
/// render_plan.py:2267 `STATION_D`: a walnut service station off its wall or glass.
pub const STATION_D: Num = ROOM_SIDEBOARD_D;
/// render_plan.py:2269 `WINDOW_LEDGE_D`: a window bar ledge on the glass.
pub const WINDOW_LEDGE_D: Num = LEDGE_D;
/// render_plan.py:2272 `WINDOW_LEDGE_MIN`: stools on the shortest ledge run kept.
pub const WINDOW_LEDGE_MIN: Num = Int(3);
/// render_plan.py:2315 `GLASS_FURNITURE_SET`: built-in seating and stations off a glass line.
pub const GLASS_FURNITURE_SET: Num = Float(0.5);
/// render_plan.py:2319 `BENCHES_SOUTH`: south dining's built-in benches (none).
pub const BENCHES_SOUTH: [[Num; 4]; 0] = [];
/// render_plan.py:2323 `DINING_CORE`: core-side dining's tables (none: the platform takes the zone).
pub const DINING_CORE: [[Num; 5]; 0] = [];
/// render_plan.py:2324 `BOOTHS_CORE`: core-side dining's booths (none).
pub const BOOTHS_CORE: [[Num; 5]; 0] = [];
/// render_plan.py:2325 `BENCHES_CORE`: core-side dining's benches (none).
pub const BENCHES_CORE: [[Num; 4]; 0] = [];
/// render_plan.py:2353 `WING_BANQUETTE_Y`: the east wing's banquette tables (y).
pub const WING_BANQUETTE_Y: [Num; 8] = ints([39, 59, 79, 99, 140, 160, 180, 200]);
/// render_plan.py:2355 `WING_TWO_Y`: the east wing's 2-tops (y).
pub const WING_TWO_Y: [Num; 8] = ints([40, 57, 74, 91, 140, 157, 174, 191]);
/// render_plan.py:2360 `BOOTHS_WING`: the east wing's booths (none).
pub const BOOTHS_WING: [[Num; 5]; 0] = [];
/// render_plan.py:2379 `LEDGES_SOUTH`: south dining's window ledges (none).
pub const LEDGES_SOUTH: [[Num; 5]; 0] = [];
/// render_plan.py:2383 `LEDGES_LOUNGE`: the lounge's window ledges (none).
pub const LEDGES_LOUNGE: [[Num; 5]; 0] = [];

/// render_plan.py:2276 `booth_bbox`: a grill booth's footprint, the table's top along its axis with a built-in bench
/// BANQUETTE_GAP off each long side.
#[must_use]
pub fn booth_bbox(cx: Num, cy: Num, seats: Num, rot: bool) -> [Num; 4] {
    let length = SEAT_PITCH * seats.floordiv(2);
    let depth = if seats == 6 { TABLE_DEPTH } else { TABLE_DEPTH_SMALL };
    let half = depth / 2 + BANQUETTE_GAP + BANQUETTE_DEPTH;
    if rot {
        [cx - half, cy - length / 2, cx + half, cy + length / 2]
    } else {
        [cx - length / 2, cy - half, cx + length / 2, cy + half]
    }
}

/// `booth_across[seats]`: a booth's width across its benches.
#[must_use]
pub fn booth_across(seats: Num) -> Num {
    BOOTH_ACROSS
        .iter()
        .find(|(s, _)| *s == seats)
        .map(|(_, w)| *w)
        .unwrap_or_default()
}

/// render_plan.py:2289 `ledge_runs`: window-ledge rects (x0, y0, x1, y1, face) on the glass line `line` from a0 to
/// a1, broken where the ledge and its stools come within CLEAR_COLUMN of a ring column and round the spans in `keep`;
/// each run's ends on whole studs.
#[must_use]
pub fn ledge_runs(line: Num, a0: Num, a1: Num, face: Num, horizontal: bool, keep: &[[Num; 2]]) -> Vec<[Num; 5]> {
    let d = *WINDOW_LEDGE_REACH;
    let outward = face == FACE_N || face == FACE_E;
    let (c0, c1) = if outward { (line, line + d) } else { (line - d, line) };
    let mut cuts = keep.to_vec();
    for &[px, py_] in COLS.iter() {
        let (p, q) = if horizontal { (px, py_) } else { (py_, px) };
        let off = py::max_from(Int(0), [c0 - q, q - c1]);
        let r = COL_R + CLEAR_COLUMN;
        if off < r {
            let hw = Float(py::sqrt(r * r - off * off));
            cuts.push([p - hw, p + hw]);
        }
    }
    cuts.sort_by(|a, b| py::order_seq(a, b));
    cuts.push([a1, a1]);
    let mut runs = Vec::new();
    let mut pos = a0;
    for [b0, b1] in cuts {
        let (lo, hi) = (py::ceil(pos), py::floor(py::min(b0, a1)));
        if hi - lo >= WINDOW_LEDGE_MIN * STOOL_PITCH {
            runs.push((lo, hi));
        }
        pos = py::max(pos, b1);
    }
    let (w0, w1) = if outward {
        (line, line + WINDOW_LEDGE_D)
    } else {
        (line - WINDOW_LEDGE_D, line)
    };
    runs.into_iter()
        .map(|(lo, hi)| {
            if horizontal {
                [lo, w0, hi, w1, face]
            } else {
                [w0, lo, w1, hi, face]
            }
        })
        .collect()
}

lazy! {
    /// render_plan.py:2268 `STATION_L`: a service station's length.
    STATION_L: Num = 2 * SEAT_PITCH;
    /// render_plan.py:2271 `WINDOW_LEDGE_REACH`: glass line to the window-ledge stools' backs.
    WINDOW_LEDGE_REACH: Num = WINDOW_LEDGE_D + COMMUNAL_STOOL_SET + STOOL_HALF;
    /// render_plan.py:2285 `booth_across`: (seats, width) a booth's width across its benches.
    BOOTH_ACROSS: [(Num, Num); 2] = [Int(4), Int(6)].map(|s| (s, 2 * booth_bbox(Int(0), Int(0), s, false)[3]));
    /// render_plan.py:2314 `DINING_SOUTH`: (cx, cy, seats, rot, sides) south dining's tables.
    DINING_SOUTH: Vec<[Num; 5]> = SOUTH_TABLE_Y.iter().map(|&y| [SOUTH_TABLE_X[0], y, Int(6), Int(0), SIDES_BOTH]).collect();
    /// render_plan.py:2317 `BOOTHS_SOUTH`: (cx, cy, seats, rot, mouth) the 6-seat booths on the portal glass.
    BOOTHS_SOUTH: Vec<[Num; 5]> = [Int(42), Int(58), Int(74)]
        .map(|y| [INT_X - GLASS_FURNITURE_SET - 3 * SEAT_PITCH / 2, y, Int(6), Int(0), FACE_W])
        .to_vec();
    /// render_plan.py:2329 `DINING_NORTH`: north dining's tables, two staggered rows.
    DINING_NORTH: Vec<[Num; 5]> = std::iter::once([Float(23.5), Int(182), Int(2), Int(0), SIDES_BOTH])
        .chain(
            [37.5, 57.5, 77.5, 97.5, 117.5]
                .map(|x| [Float(x), Int(182), Int(6), Int(0), SIDES_BOTH]),
        )
        .chain(
            [(27.5, 6), (47.5, 6), (67.5, 6), (81.5, 2), (91.5, 2), (107.5, 6), (121.5, 2)]
                .map(|(x, s)| [Float(x), Int(200), Int(s), Int(0), SIDES_BOTH]),
        )
        .collect();
    /// render_plan.py:2335 `BOOTHS_NORTH`: the 6-seat booths on the west and portal glass.
    BOOTHS_NORTH: Vec<[Num; 5]> = [Int(0), Int(1)]
        .map(|k| {
            [
                GLASS_IN + GLASS_FURNITURE_SET + 3 * SEAT_PITCH / 2,
                KITCHEN[3] + (2 * k + 1) * booth_across(Int(6)) / 2,
                Int(6),
                Int(0),
                FACE_E,
            ]
        })
        .into_iter()
        .chain([Int(0), Int(1)].map(|k| {
            [
                INT_X - GLASS_FURNITURE_SET - 3 * SEAT_PITCH / 2,
                172 + (2 * k + 1) * booth_across(Int(6)) / 2,
                Int(6),
                Int(0),
                FACE_W,
            ]
        }))
        .collect();
    /// render_plan.py:2344 `DINING_NORTH_BANQUETTE`: the north banquette's tables, a bench on one side.
    DINING_NORTH_BANQUETTE: Vec<[Num; 5]> =
        BANQUETTE_TABLE_X.iter().map(|&x| [x, *BANQUETTE_TABLE_Y, Int(6), Int(0), SIDES_LOW]).collect();
    /// render_plan.py:2346 `BENCHES_NORTH`: the north banquette.
    BENCHES_NORTH: [[Num; 4]; 1] = [*BANQUETTE];
    /// render_plan.py:2350 `WING_BANQUETTE_X`: the east wing's portal-glass banquette's tables (x).
    WING_BANQUETTE_X: Num = PORTAL_X1 + 0.5 + BANQUETTE_DEPTH + BANQUETTE_GAP + TABLE_DEPTH / 2;
    /// render_plan.py:2356 `DINING_WING`: the east wing's banquette tables and 2-tops.
    DINING_WING: Vec<[Num; 5]> = WING_BANQUETTE_Y
        .iter()
        .map(|&y| [*WING_BANQUETTE_X, y, Int(6), Int(1), SIDES_HIGH])
        .chain(WING_TWO_Y.iter().map(|&y| [Float(223.5), y, Int(2), Int(0), SIDES_BOTH]))
        .collect();
    /// render_plan.py:2361 `BENCHES_WING`: the portal glass banquette, two runs.
    BENCHES_WING: [[Num; 4]; 2] = [
        [
            PORTAL_X1 + 0.5,
            WING_BANQUETTE_Y[0] - TABLE_DEPTH,
            PORTAL_X1 + 0.5 + BANQUETTE_DEPTH,
            WING_BANQUETTE_Y[3] + TABLE_DEPTH,
        ],
        [
            PORTAL_X1 + 0.5,
            WING_BANQUETTE_Y[4] - TABLE_DEPTH,
            PORTAL_X1 + 0.5 + BANQUETTE_DEPTH,
            WING_BANQUETTE_Y[7] + TABLE_DEPTH,
        ],
    ];
    /// render_plan.py:2368 `LEDGES_WING`: the east glass's window ledges, broken round C1 to C3.
    LEDGES_WING: Vec<[Num; 5]> = ledge_runs(PLATE - GLASS_IN, GLASS_IN, PLATE - GLASS_IN, FACE_W, false, &[]);
    /// render_plan.py:2373 `LEDGES_HALL`: the hall's south glass either side of the DJ.
    LEDGES_HALL: Vec<[Num; 5]> = ledge_runs(GLASS_IN, CHANNELS[0][2], DJ_SPEAKERS[0][0] - HWA_PIECE_GAP, FACE_N, true, &[])
        .into_iter()
        .chain(ledge_runs(GLASS_IN, DJ_SPEAKERS[1][2] + HWA_PIECE_GAP, CHANNELS[1][0], FACE_N, true, &[]))
        .collect();
    /// render_plan.py:2387 `DINING_PLATFORM`: the floor-seating platform, one riser high.
    DINING_PLATFORM: [Num; 4] = [Int(106), Int(146), INT_X - GLASS_FURNITURE_SET, Int(166)];
    /// render_plan.py:2391 `DINING_SOBANS`: (cx, cy, seats, rot) the platform's sobans.
    DINING_SOBANS: Vec<[Num; 4]> = CORE_SIDE_TABLE_X.iter().map(|&x| [x, Int(156), Int(6), Int(0)]).collect();
    /// render_plan.py:2396 `STATIONS`: the walnut service stations, one per dining area.
    STATIONS: [[Num; 5]; 4] = [
        [Int(60), CORE[3], 60 + *STATION_L, CORE[3] + STATION_D, FACE_N],
        [INT_X - GLASS_FURNITURE_SET - STATION_D, Int(18), INT_X - GLASS_FURNITURE_SET, 18 + *STATION_L, FACE_W],
        [INT_X - GLASS_FURNITURE_SET - STATION_D, Int(132), INT_X - GLASS_FURNITURE_SET, 132 + *STATION_L, FACE_W],
        [PORTAL_X1 + 0.5, Int(213), PORTAL_X1 + 0.5 + STATION_D, 213 + *STATION_L, FACE_E],
    ];
    /// render_plan.py:2406 `DINING_BOOTHS`: every zone's booths.
    DINING_BOOTHS: Vec<[Num; 5]> = BOOTHS_SOUTH
        .iter()
        .chain(BOOTHS_CORE.iter())
        .chain(BOOTHS_NORTH.iter())
        .chain(BOOTHS_WING.iter())
        .copied()
        .collect();
    /// render_plan.py:2407 `DINING_BENCHES`: every zone's benches.
    DINING_BENCHES: Vec<[Num; 4]> = BENCHES_SOUTH
        .iter()
        .chain(BENCHES_CORE.iter())
        .chain(BENCHES_NORTH.iter())
        .chain(BENCHES_WING.iter())
        .copied()
        .collect();
    /// render_plan.py:2408 `DINING_LEDGES`: every zone's window ledges.
    DINING_LEDGES: Vec<[Num; 5]> = LEDGES_WING
        .iter()
        .chain(LEDGES_HALL.iter())
        .chain(LEDGES_SOUTH.iter())
        .chain(LEDGES_LOUNGE.iter())
        .copied()
        .collect();
    /// render_plan.py:2409 `DINING_LEDGE_STOOLS`: per ledge, its stools' centres along it.
    DINING_LEDGE_STOOLS: Vec<Vec<Num>> = DINING_LEDGES
        .iter()
        .map(|r| {
            if r[4] == FACE_N || r[4] == FACE_S {
                pitch_row(r[0], r[2], STOOL_PITCH)
            } else {
                pitch_row(r[1], r[3], STOOL_PITCH)
            }
        })
        .collect();
}
