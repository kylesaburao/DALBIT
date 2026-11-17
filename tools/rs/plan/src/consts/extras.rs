//! render_plan.py's 5c3 main-floor and portal extras (lines 397 to 473): positions and walk targets of the meat
//! fridge, the waiting lounge, the coffee bar, the wine wall, the hall planters and vases, the channel lanterns, the
//! terrace heaters, the lawn game table, the lean rails and telescopes, the drinks cart and the planter bays it
//! dresses.

use super::core_kitchen::{CORE_WALL, WORDMARK};
use super::furniture::{
    AGING_CABINET_L, BALUSTRADE_INSET, CHAIR_GAP, CHAIR_W, HWA_PIECE_GAP, HWA_PLANTER, NOOK_DISPLAY_D, PEDESTAL_W,
    SEAT_PITCH,
};
use super::layout::{
    CABANA_Y, HOST_DESK, HOST_DESK_D, LOUNGE_SOFA_X, LOUNGE_TABLE_HALF, LOUNGE_TABLE_X, LOUNGER_X, PLANTER_BAYS,
    PLANTER_X, PLANTER_Y, TERRACE_Y,
};
use super::lazy;
use super::lower::{BAR_STOOL_SET, BENCH_ROWS, ROOM_WALL, STOOL_HALF};
use super::settled::{
    CABANA_X, CHANNEL_CUBE_INSET, CHANNEL_CUBE_STEP, CHANNEL_CUBE_Y, CHANNELS, CLEAR_AISLE, CORE, CROSS, CROSS_SPAN,
    FLIGHT_W, INT_X, PLATE, PORTAL_X1, TERRACE_X, VOID,
};
use crate::num::{Int, Num};
use crate::py;

/// render_plan.py:449 `GAME_TABLE_S`: the lawn game table's top side.
pub const GAME_TABLE_S: Num = SEAT_PITCH;
/// render_plan.py:450 `GAME_CUSHION`: its floor cushions' side.
pub const GAME_CUSHION: Num = CHAIR_W;
/// render_plan.py:452 `LEAN_D`: the lean rail on the portal-end balustrades.
pub const LEAN_D: Num = ROOM_WALL;

lazy! {
    /// render_plan.py:400 `MEAT_FRIDGE`: the lit meat display fridge beside the host desk.
    MEAT_FRIDGE: [Num; 4] = [
        HOST_DESK[2] + HWA_PIECE_GAP,
        HOST_DESK[1],
        HOST_DESK[2] + HWA_PIECE_GAP + *AGING_CABINET_L,
        CORE[1],
    ];
    /// render_plan.py:404 `WAIT_SOFA_D`: the waiting lounge's sofa and armchairs' depth.
    WAIT_SOFA_D: Num = LOUNGE_SOFA_X[0][1] - LOUNGE_SOFA_X[0][0];
    /// render_plan.py:406 `WAIT_TABLE_D`: its coffee table's depth.
    WAIT_TABLE_D: Num = LOUNGE_TABLE_X[1] - LOUNGE_TABLE_X[0];
    /// render_plan.py:408 `WAIT_GAP`: seat front to table.
    WAIT_GAP: Num = LOUNGE_TABLE_X[0] - LOUNGE_SOFA_X[0][1];
    /// render_plan.py:409 `WAIT_LOUNGE`: the waiting lounge in front of the wordmark.
    WAIT_LOUNGE: [Num; 4] = [
        WORDMARK[2] - 2 * LOUNGE_TABLE_HALF - 2 * (*WAIT_GAP + *WAIT_SOFA_D),
        CORE[1] - *WAIT_SOFA_D - *WAIT_GAP - *WAIT_TABLE_D,
        WORDMARK[2],
        CORE[1],
    ];
    /// render_plan.py:415 `COFFEE_BAR`: the coffee and tea bar on the core's west face.
    COFFEE_BAR: [Num; 4] = [
        CORE[0] - HOST_DESK_D,
        CORE[1] + HWA_PIECE_GAP,
        CORE[0],
        CORE[1] + HWA_PIECE_GAP + 3 * SEAT_PITCH,
    ];
    /// render_plan.py:419 `WINE_WALL`: the lit wine wall on the core's east face.
    WINE_WALL: [Num; 4] = [CORE[2], CROSS[1] + CROSS_SPAN / 2, CORE[2] + NOOK_DISPLAY_D, CORE[3] - CORE_WALL];
    /// render_plan.py:423 `HALL_PLANTERS`: the stone planters at the head of each water channel.
    HALL_PLANTERS: Vec<[Num; 4]> = CHANNELS
        .iter()
        .map(|c| [c[0] + CHANNEL_CUBE_INSET, VOID[3], c[2] - CHANNEL_CUBE_INSET, VOID[3] + HWA_PLANTER])
        .collect();
    /// render_plan.py:430 `VASE_PLINTHS`: three celadon vases on plinths along the void's north rail.
    VASE_PLINTHS: Vec<[Num; 4]> = py::upto(Int(3))
        .into_iter()
        .map(|k| FLIGHT_W[1][0] + (k + 0.5) * (FLIGHT_W[1][1] - FLIGHT_W[1][0]) / 3)
        .map(|x| [x - HWA_PLANTER / 2, VOID[3] + HWA_PLANTER, x + HWA_PLANTER / 2, VOID[3] + 2 * HWA_PLANTER])
        .collect();
    /// render_plan.py:435 `CHANNEL_LANTERN_Y`: the channels' stone lanterns (y).
    CHANNEL_LANTERN_Y: [Num; 2] = [
        CHANNEL_CUBE_Y[0] + CHANNEL_CUBE_STEP / 2,
        CHANNEL_CUBE_Y[CHANNEL_CUBE_Y.len() - 1] - CHANNEL_CUBE_STEP / 2,
    ];
    /// render_plan.py:438 `CHANNEL_LANTERNS`: a stone lantern in each channel at each lantern line.
    CHANNEL_LANTERNS: Vec<[Num; 4]> = CHANNELS
        .iter()
        .flat_map(|c| {
            CHANNEL_LANTERN_Y.iter().map(move |&y| {
                [
                    (c[0] + c[2]) / 2 - PEDESTAL_W / 2,
                    y - PEDESTAL_W / 2,
                    (c[0] + c[2]) / 2 + PEDESTAL_W / 2,
                    y + PEDESTAL_W / 2,
                ]
            })
        })
        .collect();
    /// render_plan.py:441 `TERRACE_PITCH`: the terrace grills' pitch.
    TERRACE_PITCH: Num = TERRACE_Y[1] - TERRACE_Y[0];
    /// render_plan.py:442 `HEATERS`: the terrace patio heaters, one per grill.
    HEATERS: Vec<[Num; 2]> = {
        let mut ys = vec![TERRACE_Y[0] - *TERRACE_PITCH / 2];
        ys.extend(
            TERRACE_Y
                .windows(2)
                .filter(|w| w[1] - w[0] == *TERRACE_PITCH)
                .map(|w| (w[0] + w[1]) / 2),
        );
        ys.push(TERRACE_Y[TERRACE_Y.len() - 1] + *TERRACE_PITCH / 2);
        ys.into_iter().map(|y| [TERRACE_X, y]).collect()
    };
    /// render_plan.py:447 `GAME_TABLE`: the low game table on the lawn.
    GAME_TABLE: [Num; 2] = [*CABANA_X, (CABANA_Y[1] + CABANA_Y[2]) / 2];
    /// render_plan.py:451 `GAME_REACH`: table centre to the cushions' outer edge.
    GAME_REACH: Num = py::round_to(GAME_TABLE_S / 2 + CHAIR_GAP + GAME_CUSHION, 2);
    /// render_plan.py:454 `LEAN_RAILS`: the lean rails on the portal-end balustrades.
    LEAN_RAILS: [[Num; 4]; 2] = [
        [INT_X, BALUSTRADE_INSET, PORTAL_X1, BALUSTRADE_INSET + LEAN_D],
        [INT_X, py::round_to(PLATE - BALUSTRADE_INSET - LEAN_D, 2), PORTAL_X1, PLATE - BALUSTRADE_INSET],
    ];
    /// render_plan.py:456 `TELESCOPE_X`: the viewing telescopes east of the loungers.
    TELESCOPE_X: Vec<Num> = [Int(1), Int(2)]
        .into_iter()
        .map(|k| LOUNGER_X[LOUNGER_X.len() - 1] + k * (LOUNGER_X[1] - LOUNGER_X[0]))
        .collect();
    /// render_plan.py:459 `TELESCOPES`: the telescopes at both open ends.
    TELESCOPES: Vec<[Num; 2]> = TELESCOPE_X
        .iter()
        .flat_map(|&x| {
            [
                BALUSTRADE_INSET + LEAN_D + PEDESTAL_W / 2,
                PLATE - BALUSTRADE_INSET - LEAN_D - PEDESTAL_W / 2,
            ]
            .map(|y| [x, py::round_to(y, 2)])
        })
        .collect();
    /// render_plan.py:461 `CART_Y`: the terrace drinks cart's y range.
    CART_Y: [Num; 2] = [BENCH_ROWS[0][1] + CLEAR_AISLE, PLANTER_Y[1][0]];
    /// render_plan.py:463 `CART_STRIP`: the bartender's work strip against the planters.
    CART_STRIP: [Num; 4] = [PLANTER_X[0] - 4.5, CART_Y[0], PLANTER_X[0], CART_Y[1]];
    /// render_plan.py:467 `CART_COUNTER`: the cart's counter.
    CART_COUNTER: [Num; 4] = [CART_STRIP[0] - 4, CART_Y[0], CART_STRIP[0], CART_Y[1]];
    /// render_plan.py:468 `CART_STOOL_X`: the cart's stool centres (x).
    CART_STOOL_X: Num = CART_COUNTER[0] - BAR_STOOL_SET;
    /// render_plan.py:469 `CART_RECT`: the cart's whole footprint.
    CART_RECT: [Num; 4] = [*CART_STOOL_X - STOOL_HALF, CART_Y[0], PLANTER_X[0], CART_Y[1]];
    /// render_plan.py:470 `PINE_BAYS`: the two trough bays flanking the openings' break (0-based).
    PINE_BAYS: Vec<Num> = PLANTER_BAYS
        .iter()
        .enumerate()
        .filter(|(_, b)| b[3] == PLANTER_Y[1][1] || b[1] == PLANTER_Y[2][0])
        .filter_map(|(i, _)| i64::try_from(i).ok().map(Int))
        .collect();
    /// render_plan.py:473 `HERB_BAY`: the bay south of them, the kitchen's herb garden.
    HERB_BAY: Num = PINE_BAYS[0] - 1;
}
