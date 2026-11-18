//! render_plan.py's levels and stair (lines 209 to 233): the floors' heights, the avatar and door heights, the stair's
//! landing, risers and treads, and the walkability starts.

use super::core_kitchen::LOBBY_SPAWN;
use super::lazy;
use super::settled::{CLEAR_PRIMARY, FLIGHT_W, LANDING_Y, SHAFT, VOID};
use crate::num::{Float, Int, Num};

/// render_plan.py:209 `Z_DECK_BOT`: the deck's underside.
pub const Z_DECK_BOT: Num = Int(-12);
/// render_plan.py:210 `Z_LOWER`: the lower floor's finished floor.
pub const Z_LOWER: Num = Int(0);
/// render_plan.py:211 `Z_LOWER_CEIL`: the lower floor's ceiling.
pub const Z_LOWER_CEIL: Num = Int(16);
/// render_plan.py:212 `Z_MAIN`: the main floor.
pub const Z_MAIN: Num = Int(20);
/// render_plan.py:216 `AVATAR_H`: an avatar's height.
pub const AVATAR_H: Num = Float(5.5);
/// render_plan.py:217 `PLAYER_W`: the narrowest a player collides.
pub const PLAYER_W: Num = Int(1);
/// render_plan.py:218 `DOOR_H`: every door and sliding opening but the lifts'.
pub const DOOR_H: Num = Int(10);
/// render_plan.py:219 `LIFT_DOOR_H`: the lift doors' openings and leaves.
pub const LIFT_DOOR_H: Num = Float(8.5);
/// render_plan.py:223 `STAIR_RISER`: a stair riser.
pub const STAIR_RISER: Num = Int(1);
/// render_plan.py:227 `LANDING_N`: the landing runs north to the light shaft.
pub const LANDING_N: Num = SHAFT[1];
/// render_plan.py:229 `GUARD_JOINT_W`: where the west flight's guards meet the landing's.
pub const GUARD_JOINT_W: Num = LANDING_Y;

lazy! {
    /// render_plan.py:213 `Z_RAFT`: the oak rafts.
    Z_RAFT: Num = Z_MAIN + 24;
    /// render_plan.py:214 `Z_SOFFIT`: the main floor's soffit.
    Z_SOFFIT: Num = Z_MAIN + 48;
    /// render_plan.py:215 `Z_DECK_TOP`: the deck's top.
    Z_DECK_TOP: Num = *Z_SOFFIT + 12;
    /// render_plan.py:221 `KITCHEN_WALL_H`: the kitchen's east wall.
    KITCHEN_WALL_H: Num = DOOR_H + 2;
    /// render_plan.py:222 `Z_LANDING`: the stair landing, halfway between the floors.
    Z_LANDING: Num = (Z_MAIN + Z_LOWER).floordiv(2);
    /// render_plan.py:224 `STAIR_TREAD`: a tread's depth.
    STAIR_TREAD: Num = (VOID[3] - LANDING_Y).floordiv((Z_MAIN - *Z_LANDING).floordiv(STAIR_RISER));
    /// render_plan.py:226 `ARRIVAL_MAIN`: the main floor's walkability start.
    ARRIVAL_MAIN: [Num; 2] = *LOBBY_SPAWN;
    /// render_plan.py:232 `GUARD_JOINT_E`: where the east flight's guards meet the landing's.
    GUARD_JOINT_E: Num = LANDING_Y + *STAIR_TREAD;
    /// render_plan.py:233 `ARRIVAL_LOWER`: the stair foot.
    ARRIVAL_LOWER: [Num; 2] = [(FLIGHT_W[1][0] + FLIGHT_W[1][1]) / 2, VOID[3] + CLEAR_PRIMARY / 2 + 2];
}
