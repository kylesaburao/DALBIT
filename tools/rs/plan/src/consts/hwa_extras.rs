//! render_plan.py's HWA lower extras and the bars' pickups (lines 1086 to 1176): the club chair's reach, the reading
//! nook, the fridges and the dry-aging cabinet, the screens, planters, shelves, sideboards and folding screens, the
//! stair-foot inlay, the communal counter's duct and louvres, the plan's facing yaws and the drinks pickups.

use super::extras::{CART_STRIP, CART_Y};
use super::furniture::{
    AGING_CABINET_D, AGING_CABINET_L, BYEONGPUNG_D, COMMUNAL, HWA_CASE_D, HWA_INLAY_S, HWA_OPEN_TABLES, HWA_PIECE_GAP,
    HWA_PLANTER, HWA_SCREEN_T, HWA_SHELF_D, KIMCHI_FRIDGE_L, NOOK_DISPLAY_D, ROOM_SIDEBOARD_D, SEAT_PITCH,
    SOJU_FRIDGE_L,
};
use super::hwa_seating::{HWA_DOWN_PITCH, WEST_RESTROOM_ROOM, WEST_ROOM_TABLE_GAP, WEST_ROOM_TABLES, WEST_SOBAN};
use super::lazy;
use super::levels::ARRIVAL_LOWER;
use super::lower::{
    BACK_BAR, BAR_COUNTER, CLUB_CHAIR_GAP, CLUB_CHAIR_HALF, CLUB_TABLE_HALF, LOWER_WALL, NORTH_ROOMS, SERVICE_BACK,
    SERVICE_BAR, TRENCH_INSET, TRENCH_W, UMBRA_BACK, UMBRA_BAR, WEST_ROOM_X, WEST_ROOMS,
};
use super::settled::{BAR_GLASS, CLEAR_AISLE, CLEAR_COLUMN, COL_R, CORE, INT_X, PLATE, RING, SHAFT};
use super::shapes::{BOTH_SIDES, pitch_row, table_bbox};
use crate::num::{Float, Int, Num};
use crate::py;

/// render_plan.py:1159 `FACE_N`: the plan yaw of a seat or front facing north (counter-clockwise from north).
pub const FACE_N: Num = Int(0);
/// render_plan.py:1159 `FACE_W`: facing west.
pub const FACE_W: Num = Int(90);
/// render_plan.py:1159 `FACE_S`: facing south.
pub const FACE_S: Num = Int(180);
/// render_plan.py:1159 `FACE_E`: facing east.
pub const FACE_E: Num = Int(270);
/// render_plan.py:1161 `CART_BAR_STAND`: a worker's stand off a work top (Kit.Npc.CounterGap, which the plan can't
/// read).
pub const CART_BAR_STAND: Num = Float(0.9);
/// render_plan.py:1176 `ROOM_COAT_RACK`: a private room's standing coat rack's side.
pub const ROOM_COAT_RACK: Num = NOOK_DISPLAY_D;

lazy! {
    /// render_plan.py:1086 `CLUB_CHAIR_OFF`: club table centre to chair centre.
    CLUB_CHAIR_OFF: Num = py::round_to(CLUB_TABLE_HALF + CLUB_CHAIR_GAP + CLUB_CHAIR_HALF, 2);
    /// render_plan.py:1088 `BANQUETTE_REACH`: a bench front to the far side of the chair opposite.
    BANQUETTE_REACH: Num = py::round_to(2 * (CLUB_CHAIR_GAP + CLUB_TABLE_HALF + CLUB_CHAIR_HALF), 2);
    /// render_plan.py:1090 `NOOK_READING`: the reading nook's side table.
    NOOK_READING: [Num; 2] = [INT_X - CLUB_CHAIR_HALF, LOWER_WALL[1] + CLUB_CHAIR_HALF + *CLUB_CHAIR_OFF];
    /// render_plan.py:1095 `AGING_CABINET`: the lit dry-aging cabinet on the core's south face.
    AGING_CABINET: [Num; 4] = [
        CORE[0] + HWA_PIECE_GAP,
        CORE[1] - AGING_CABINET_D,
        CORE[0] + HWA_PIECE_GAP + *AGING_CABINET_L,
        CORE[1],
    ];
    /// render_plan.py:1098 `SOJU_FRIDGE`: the lit soju and makgeolli fridge beside it.
    SOJU_FRIDGE: [Num; 4] = [
        AGING_CABINET[2] + HWA_PIECE_GAP,
        CORE[1] - HWA_CASE_D,
        AGING_CABINET[2] + HWA_PIECE_GAP + SOJU_FRIDGE_L,
        CORE[1],
    ];
    /// render_plan.py:1102 `KIMCHI_FRIDGE`: the lit kimchi fridge on the core's west face.
    KIMCHI_FRIDGE: [Num; 4] = [CORE[0] - HWA_CASE_D, RING[1] - KIMCHI_FRIDGE_L / 2, CORE[0], RING[1] + KIMCHI_FRIDGE_L / 2];
    /// render_plan.py:1106 `_open1`: the open-floor table by the glass bar, with its chairs.
    _OPEN1: [Num; 4] = table_bbox(HWA_OPEN_TABLES[0][0], HWA_OPEN_TABLES[0][1], false, BOTH_SIDES, Int(4));
    /// render_plan.py:1107 `HWA_SCREENS`: the slatted walnut screens.
    HWA_SCREENS: [[Num; 4]; 4] = [
        [WEST_ROOM_X - HWA_SCREEN_T, WEST_ROOMS[1][1], WEST_ROOM_X, RING[1] - COL_R],
        [WEST_ROOM_X - HWA_SCREEN_T, RING[1] + COL_R, WEST_ROOM_X, WEST_ROOMS[2][0]],
        [
            NOOK_READING[0] - CLUB_CHAIR_HALF - CLEAR_AISLE - HWA_SCREEN_T,
            LOWER_WALL[1],
            NOOK_READING[0] - CLUB_CHAIR_HALF - CLEAR_AISLE,
            NOOK_READING[1] + *CLUB_CHAIR_OFF,
        ],
        [
            (BAR_GLASS[2] + _OPEN1[0] - HWA_SCREEN_T) / 2,
            _OPEN1[1],
            (BAR_GLASS[2] + _OPEN1[0] + HWA_SCREEN_T) / 2,
            _OPEN1[3],
        ],
    ];
    /// render_plan.py:1119 `HWA_PLANTERS`: the planter centres.
    HWA_PLANTERS: [[Num; 2]; 5] = [
        [SHAFT[0] + HWA_PLANTER / 2, SHAFT[1] - HWA_PLANTER / 2],
        [SHAFT[2] - HWA_PLANTER / 2, SHAFT[1] - HWA_PLANTER / 2],
        [LOWER_WALL[1] + HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2],
        [BAR_GLASS[0] - HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2],
        [HWA_SCREENS[2][0] - HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2],
    ];
    /// render_plan.py:1127 `HWA_SHELVES`: the wall shelving with onggi jars, ceramics and books.
    HWA_SHELVES: [[Num; 4]; 3] = [
        [BAR_GLASS[2], LOWER_WALL[1], RING[1] - COL_R, LOWER_WALL[1] + HWA_SHELF_D],
        [LOWER_WALL[1], WEST_ROOMS[0][0] - HWA_SHELF_D, WEST_ROOM_X, WEST_ROOMS[0][0]],
        [LOWER_WALL[1], RING[0] + COL_R, LOWER_WALL[1] + HWA_SHELF_D, WEST_ROOMS[0][0] - HWA_SHELF_D],
    ];
    /// render_plan.py:1134 `ROOM_SIDEBOARD_L`: a private-room sideboard's length.
    ROOM_SIDEBOARD_L: Num = *WEST_ROOM_TABLE_GAP - 2 * HWA_PIECE_GAP;
    /// render_plan.py:1136 `ROOM_SIDEBOARDS`: one sideboard per private room on its back wall.
    ROOM_SIDEBOARDS: Vec<[Num; 4]> = NORTH_ROOMS
        .iter()
        .map(|&[_, _, tx]| {
            [
                tx - *ROOM_SIDEBOARD_L / 2,
                PLATE - LOWER_WALL[1] - ROOM_SIDEBOARD_D,
                tx + *ROOM_SIDEBOARD_L / 2,
                PLATE - LOWER_WALL[1],
            ]
        })
        .chain(WEST_ROOMS.iter().zip(0i64..).filter(|(_, k)| *k != WEST_RESTROOM_ROOM).map(|(&[b, d], _)| {
            [
                LOWER_WALL[1],
                (b + d) / 2 - *ROOM_SIDEBOARD_L / 2,
                LOWER_WALL[1] + ROOM_SIDEBOARD_D,
                (b + d) / 2 + *ROOM_SIDEBOARD_L / 2,
            ]
        }))
        .collect();
    /// render_plan.py:1143 `BYEONGPUNG`: the folding screens on the west rooms' back wall.
    BYEONGPUNG: Vec<[Num; 4]> = {
        let mut spans: Vec<[Num; 2]> = WEST_ROOM_TABLES
            .iter()
            .flatten()
            .map(|&y| [y - SEAT_PITCH, y + SEAT_PITCH])
            .chain([[WEST_SOBAN[1], WEST_SOBAN[3]]])
            .collect();
        spans.sort_by(|a, b| py::order_seq(a, b));
        spans.into_iter().map(|[y0, y1]| [LOWER_WALL[1], y0, LOWER_WALL[1] + BYEONGPUNG_D, y1]).collect()
    };
    /// render_plan.py:1148 `HWA_INLAY`: the tile inlay with the brass HWA logo at the stair foot.
    HWA_INLAY: [Num; 4] = [
        ARRIVAL_LOWER[0] - *HWA_INLAY_S / 2,
        ARRIVAL_LOWER[1] - *HWA_INLAY_S / 2,
        ARRIVAL_LOWER[0] + *HWA_INLAY_S / 2,
        ARRIVAL_LOWER[1] + *HWA_INLAY_S / 2,
    ];
    /// render_plan.py:1151 `HWA_DUCT`: the extraction duct over the communal counter's trench.
    HWA_DUCT: [Num; 4] = [
        COMMUNAL[0] + TRENCH_INSET,
        (COMMUNAL[1] + COMMUNAL[3] - TRENCH_W) / 2,
        COMMUNAL[2] - TRENCH_INSET,
        (COMMUNAL[1] + COMMUNAL[3] + TRENCH_W) / 2,
    ];
    /// render_plan.py:1154 `_trench_down`: the downlights along the trench.
    _TRENCH_DOWN: Vec<Num> = pitch_row(COMMUNAL[0], COMMUNAL[2], *HWA_DOWN_PITCH);
    /// render_plan.py:1155 `HWA_LOUVRES`: the louvred panels in the duct's underside.
    HWA_LOUVRES: Vec<[Num; 4]> = _TRENCH_DOWN
        .windows(2)
        .map(|w| {
            let (a, b) = (w[0], w[1]);
            [(a + b) / 2 - *HWA_DOWN_PITCH / 4, HWA_DUCT[1], (a + b) / 2 + *HWA_DOWN_PITCH / 4, HWA_DUCT[3]]
        })
        .collect();
    /// render_plan.py:1158 `C1_CLEAR_Y`: north of this, seating in UMBRA's east is clear of column C1.
    C1_CLEAR_Y: Num = RING[0] + COL_R + CLEAR_COLUMN;
    /// render_plan.py:1164 `CART_BAR_POST`: (x, y, yaw) the drinks cart's bartender.
    CART_BAR_POST: [Num; 3] = [CART_STRIP[0] + CART_BAR_STAND, (CART_Y[0] + CART_Y[1]) / 2, FACE_W];
    /// render_plan.py:1166 `CART_BAR_PICKUP`: where a tray leaves the cart.
    CART_BAR_PICKUP: [Num; 2] = [(CART_STRIP[0] + CART_STRIP[2]) / 2, CART_Y[1] + CLEAR_AISLE / 2];
    /// render_plan.py:1173 `GLASS_BAR_PICKUP`: the glass bar's pickup.
    GLASS_BAR_PICKUP: [Num; 2] = [BAR_COUNTER[0] - CLEAR_AISLE / 2, (BACK_BAR[3] + BAR_COUNTER[1]) / 2];
    /// render_plan.py:1174 `UMBRA_BAR_PICKUP`: the UMBRA bar's pickup.
    UMBRA_BAR_PICKUP: [Num; 2] = [UMBRA_BAR[0] - CLEAR_AISLE / 2, (UMBRA_BAR[3] + UMBRA_BACK[1]) / 2];
    /// render_plan.py:1175 `SERVICE_BAR_PICKUP`: the ECLIPSE service bar's pickup.
    SERVICE_BAR_PICKUP: [Num; 2] = [(SERVICE_BACK[2] + SERVICE_BAR[0]) / 2, SERVICE_BAR[1] + CLEAR_AISLE / 2];
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::consts::core_kitchen::CORE_DOOR;

    /// render_plan.py:1101's assert: the cases stop a piece gap short of the core door.
    #[test]
    fn the_cases_stop_short_of_the_core_door() {
        assert!(
            SOJU_FRIDGE[2] <= CORE_DOOR[0] - HWA_PIECE_GAP,
            "the cases reach the core door"
        );
    }
}
