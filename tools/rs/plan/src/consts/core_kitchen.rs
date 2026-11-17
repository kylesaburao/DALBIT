//! render_plan.py's core and kitchen (lines 90 to 123): the core's walls, lift lobby, lift banks, service lift, fire
//! stair and their doors on both floors, and the main floor's kitchen.

use super::lazy;
use super::settled::{AXIS_X, CORE, GLASS_IN};
use crate::num::{Float, Int, Num, ints};

/// render_plan.py:91 `CORE_WALL`: the core's outer wall.
pub const CORE_WALL: Num = Int(2);
/// render_plan.py:92 `LOBBY_WALL`: the lift lobby's side and back walls.
pub const LOBBY_WALL: Num = Int(1);
/// render_plan.py:97 `LIFT_SIZE`: a lift shaft's extent along the lobby.
pub const LIFT_SIZE: Num = Int(10);
/// render_plan.py:98 `LIFT_PITCH`: lift shaft spacing along the lobby.
pub const LIFT_PITCH: Num = Float(10.5);
/// render_plan.py:99 `LIFTS_PER_BANK`: lifts per bank.
pub const LIFTS_PER_BANK: Num = Int(3);
/// render_plan.py:100 `LIFT_DOOR`: a lift door's width.
pub const LIFT_DOOR: Num = Int(5);
/// render_plan.py:103 `SVC_DOOR_MAIN`: the service lift door on the main floor (y range).
pub const SVC_DOOR_MAIN: [Num; 2] = ints([152, 160]);
/// render_plan.py:105 `FIRE_DOOR_MAIN`: the fire stair door on the main floor (x range).
pub const FIRE_DOOR_MAIN: [Num; 2] = ints([67, 75]);
/// render_plan.py:106 `FIRE_DOOR_LOWER`: the fire stair door on the lower floor (x range).
pub const FIRE_DOOR_LOWER: [Num; 2] = ints([78, 86]);
/// render_plan.py:107 `LOBBY_H`: the lift lobby's ceiling above its floor.
pub const LOBBY_H: Num = Int(14);
/// render_plan.py:110 `LOBBY_SPAWN_YAW`: the spawn's plan yaw.
pub const LOBBY_SPAWN_YAW: Num = Int(180);
/// render_plan.py:113 `KITCHEN`: the main floor's kitchen.
pub const KITCHEN: [Num; 4] = ints([6, 134, 36, 168]);
/// render_plan.py:114 `KITCHEN_DOOR`: the kitchen's east-wall door (y range).
pub const KITCHEN_DOOR: [Num; 2] = ints([152, 160]);
/// render_plan.py:115 `KITCHEN_COUNTER`: the kitchen counters' depth.
pub const KITCHEN_COUNTER: Num = Int(4);
/// render_plan.py:117 `KITCHEN_ISLAND`: the kitchen island.
pub const KITCHEN_ISLAND: [Num; 4] = ints([16, 145, 28, 157]);

lazy! {
    /// render_plan.py:93 `LOBBY`: the lift lobby, on both floors.
    LOBBY: [Num; 4] = [*AXIS_X - 10, CORE[1] + CORE_WALL, *AXIS_X + 10, Int(150)];
    /// render_plan.py:94 `CORE_DOOR`: the core's south double door (x range).
    CORE_DOOR: [Num; 2] = [*AXIS_X - 6, *AXIS_X + 6];
    /// render_plan.py:95 `WORDMARK`: the brass wordmark on the core's south face (x0, y, x1, y).
    WORDMARK: [Num; 4] = [*AXIS_X - 18, CORE[1] - 0.8, *AXIS_X - 8, CORE[1] - 0.8];
    /// render_plan.py:101 `SVC_LIFT`: the service lift.
    SVC_LIFT: [Num; 4] = [CORE[0] + CORE_WALL, LOBBY[3] + LOBBY_WALL, *AXIS_X - 6, CORE[3] - CORE_WALL];
    /// render_plan.py:102 `FIRE_STAIR`: the fire stair.
    FIRE_STAIR: [Num; 4] = [*AXIS_X - 4, LOBBY[3] + LOBBY_WALL, CORE[2] - CORE_WALL, CORE[3] - CORE_WALL];
    /// render_plan.py:104 `SVC_DOOR_LOWER`: the service lift door on the lower floor (x range).
    SVC_DOOR_LOWER: [Num; 2] = [SVC_LIFT[0] + 2, SVC_LIFT[0] + 10];
    /// render_plan.py:109 `LOBBY_SPAWN`: the player spawn in the main-floor lift lobby.
    LOBBY_SPAWN: [Num; 2] = [*AXIS_X, Int(138)];
    /// render_plan.py:116 `KITCHEN_WEST`: the kitchen's west counter.
    KITCHEN_WEST: [Num; 4] = [KITCHEN[0], KITCHEN[1], KITCHEN[0] + KITCHEN_COUNTER, KITCHEN[3]];
    /// render_plan.py:118 `KITCHEN_PASS`: the pass / north counter.
    KITCHEN_PASS: [Num; 4] = [KITCHEN[0], KITCHEN[3] - KITCHEN_COUNTER, KITCHEN[2], KITCHEN[3]];
    /// render_plan.py:119 `BUTCHER`: the butcher display on the south front.
    BUTCHER: [Num; 4] = [KITCHEN[0] + 6, KITCHEN[1], KITCHEN[2] - 2, KITCHEN[1] + KITCHEN_COUNTER];
    /// render_plan.py:120 `KITCHEN_SOUTH`: the south counter wall either side of the butcher display.
    KITCHEN_SOUTH: [[Num; 4]; 2] = [
        [KITCHEN[0], KITCHEN[1], BUTCHER[0], BUTCHER[3]],
        [BUTCHER[2], KITCHEN[1], KITCHEN[2], BUTCHER[3]],
    ];
    /// render_plan.py:122 `KITCHEN_BACK`: the stainless upstand between the west glass and the kitchen.
    KITCHEN_BACK: [Num; 4] = [GLASS_IN, KITCHEN[1], KITCHEN[0], KITCHEN[3]];
}
