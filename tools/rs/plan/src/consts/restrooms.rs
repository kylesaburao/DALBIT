//! render_plan.py's later module-level values (lines 3784 to 4101): the walkability grid, the corona's check margin,
//! and the 5c3 restroom pair, lift lobby pieces and the lounge's last group.

use super::hwa_seating::{WEST_RESTROOM_ROOM, index};
use super::layout::{LOUNGE_PLINTH, LOUNGE_SOFA_X, LOUNGE_TREE, LOUNGE_Y_TWO_GROUPS};
use super::lazy;
use super::lower::{LOWER_WALL, ROOM_WALL, WEST_ROOM_X, WEST_ROOMS};
use super::settled::{CLEAR_AISLE, CLEAR_COLUMN, COL_R, GLASS_IN, RING};
use crate::num::{Float, Int, Num};

/// render_plan.py:3784 `WALK_STEP`: the walkability point grid's step.
pub const WALK_STEP: Num = Float(0.5);
/// render_plan.py:3994 `corona_clear`: the corona's line keeps this far from every halo cable and line-array point
/// (a check margin only).
pub const CORONA_CLEAR: Num = Int(2);
/// render_plan.py:4080 `RR_DOOR`: a restroom door's width.
pub const RR_DOOR: Num = CLEAR_AISLE;
/// render_plan.py:4081 `RR_STALL_D`: a stall's depth.
pub const RR_STALL_D: Num = Int(5);
/// render_plan.py:4083 `RR_STALL_W`: a stall's width at least.
pub const RR_STALL_W: Num = Float(4.5);
/// render_plan.py:4084 `RR_STALLS_MAX`: stalls per room at most.
pub const RR_STALLS_MAX: Num = Int(3);
/// render_plan.py:4085 `RR_VANITY_D`: the stone vanity counter off its wall.
pub const RR_VANITY_D: Num = Int(2);
/// render_plan.py:4086 `RR_BASIN_PITCH`: one stone basin per this much vanity.
pub const RR_BASIN_PITCH: Num = Int(3);
/// render_plan.py:4087 `RR_WALL`: the restroom block's walls.
pub const RR_WALL: Num = ROOM_WALL;
/// render_plan.py:4088 `LOBBY_BENCH_D`: the lift lobby bench's depth.
pub const LOBBY_BENCH_D: Num = Float(1.6);
/// render_plan.py:4089 `LOBBY_CONSOLE_D`: the lift lobby console table's depth.
pub const LOBBY_CONSOLE_D: Num = Float(1.5);
/// render_plan.py:4090 `LOBBY_PLANTER`: the lift lobby planter's side.
pub const LOBBY_PLANTER: Num = Int(2);
/// render_plan.py:4091 `LOBBY_VITRINE_D`: the main lobby's vitrine's depth.
pub const LOBBY_VITRINE_D: Num = Int(2);
/// render_plan.py:4099 `LOUNGE_Y`: the main-floor lounge's group centre y once the restroom block takes the north
/// group: the value every function and the export see.
pub const LOUNGE_Y: [Num; 1] = [LOUNGE_Y_TWO_GROUPS[0]];

lazy! {
    /// render_plan.py:4095 `_RR_COL_N`: a restroom block's north face, CLEAR_COLUMN south of column A2.
    _RR_COL_N: Num = RING[1] - COL_R - CLEAR_COLUMN;
    /// render_plan.py:4096 `RR_BLOCK_MAIN`: the main floor's restroom block against the west glass.
    RR_BLOCK_MAIN: [Num; 4] = [
        GLASS_IN,
        LOUNGE_TREE[1] + LOUNGE_PLINTH / 2 + CLEAR_AISLE,
        LOUNGE_SOFA_X[1][1],
        *_RR_COL_N,
    ];
    /// render_plan.py:4100 `RR_LOWER_ROOM`: (y0, y1) the west room left for the lower pair.
    RR_LOWER_ROOM: [Num; 2] = WEST_ROOMS[index(WEST_RESTROOM_ROOM)];
    /// render_plan.py:4101 `RR_BLOCK_LOWER`: the lower pair's block, the room's whole footprint.
    RR_BLOCK_LOWER: [Num; 4] = [LOWER_WALL[1], RR_LOWER_ROOM[0], WEST_ROOM_X, RR_LOWER_ROOM[1]];
}
