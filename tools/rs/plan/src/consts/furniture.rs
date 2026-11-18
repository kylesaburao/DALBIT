//! render_plan.py's furniture and detail dimensions, first part (lines 235 to 326): tables, chairs, the lower floor's
//! lanes and routes, HWA's display pieces, hoods, heights, rafts, vents, fins and balustrades.

use super::core_kitchen::SVC_DOOR_LOWER;
use super::lazy;
use super::levels::ARRIVAL_LOWER;
use super::lower::{BACK_BAR_D, COMMUNAL_STOOL_SET, LOWER_TILE, ROOM_WALL, STOOL_HALF, WEST_ROOM_X};
use super::settled::{BAR_DOOR, BAR_GLASS, CLEAR_AISLE, CLEAR_PRIMARY, CORE, INT_X, UMBRA_DOOR};
use crate::num::{Float, Int, Num, floats, ints};
use crate::py;

/// render_plan.py:236 `SEAT_PITCH`: chair spacing along a grill table's long side.
pub const SEAT_PITCH: Num = Int(4);
/// render_plan.py:237 `TABLE_DEPTH`: a 6-seat table's depth.
pub const TABLE_DEPTH: Num = Int(6);
/// render_plan.py:238 `TABLE_DEPTH_SMALL`: a 4-seat table's depth.
pub const TABLE_DEPTH_SMALL: Num = Int(5);
/// render_plan.py:242 `COMMUNAL_STOOL_PITCH`: communal stools a grill-table seat apart.
pub const COMMUNAL_STOOL_PITCH: Num = SEAT_PITCH;
/// render_plan.py:256 `CHAIR_W`: a chair's width along the table.
pub const CHAIR_W: Num = Float(2.4);
/// render_plan.py:257 `CHAIR_GAP`: table edge to chair.
pub const CHAIR_GAP: Num = Float(0.8);
/// render_plan.py:258 `CHAIR_DEPTH`: a chair's depth away from the table.
pub const CHAIR_DEPTH: Num = Float(2.0);
/// render_plan.py:259 `HWA_OPEN_TABLES`: the 4-seat grill tables on HWA's open floor.
pub const HWA_OPEN_TABLES: [[Num; 2]; 2] = [ints([102, 26]), ints([137, 150])];
/// render_plan.py:262 `NOOK_DISPLAY_D`: the UMBRA-door display pieces' depth.
pub const NOOK_DISPLAY_D: Num = Int(2);
/// render_plan.py:263 `NOOK_DISPLAY_L`: their length along the wall.
pub const NOOK_DISPLAY_L: Num = Int(6);
/// render_plan.py:264 `NOOK_DISPLAY_SET`: door jamb to a display piece.
pub const NOOK_DISPLAY_SET: Num = Int(2);
/// render_plan.py:276 `HWA_CASE_D`: HWA lower's lit glass cases off their wall.
pub const HWA_CASE_D: Num = NOOK_DISPLAY_D;
/// render_plan.py:278 `AGING_CABINET_D`: the dry-aging cabinet off its wall.
pub const AGING_CABINET_D: Num = BACK_BAR_D;
/// render_plan.py:281 `SOJU_FRIDGE_L`: the soju and makgeolli fridge's length.
pub const SOJU_FRIDGE_L: Num = NOOK_DISPLAY_L;
/// render_plan.py:282 `KIMCHI_FRIDGE_L`: the kimchi fridge's length.
pub const KIMCHI_FRIDGE_L: Num = SEAT_PITCH;
/// render_plan.py:283 `HWA_SHELF_D`: HWA's wall shelving off its wall.
pub const HWA_SHELF_D: Num = Float(1.5);
/// render_plan.py:284 `HWA_SCREEN_T`: the slatted walnut screens.
pub const HWA_SCREEN_T: Num = ROOM_WALL;
/// render_plan.py:285 `HWA_PLANTER`: an HWA planter box's side.
pub const HWA_PLANTER: Num = NOOK_DISPLAY_D;
/// render_plan.py:286 `HWA_PIECE_GAP`: the gap between neighbouring pieces on one wall.
pub const HWA_PIECE_GAP: Num = Int(1);
/// render_plan.py:288 `ROOM_SIDEBOARD_D`: private-room sideboards off the back wall.
pub const ROOM_SIDEBOARD_D: Num = Int(2);
/// render_plan.py:289 `BYEONGPUNG_D`: a six-panel folding screen off a back wall.
pub const BYEONGPUNG_D: Num = Int(1);
/// render_plan.py:291 `HOOD_R`: a 6-seat hood's radius.
pub const HOOD_R: Num = Float(2.4);
/// render_plan.py:292 `HOOD_R_SMALL`: a 4-seat hood's radius.
pub const HOOD_R_SMALL: Num = Float(2.0);
/// render_plan.py:293 `GRILL_R`: a grill's radius as a fraction of its hood's.
pub const GRILL_R: Num = Float(0.58);
/// render_plan.py:294 `TABLE_TOP_Z`: a table top's underside above its floor.
pub const TABLE_TOP_Z: Num = Float(2.1);
/// render_plan.py:296 `TABLE_TOP_T`: a table top's thickness.
pub const TABLE_TOP_T: Num = Float(0.5);
/// render_plan.py:297 `SEAT_Z`: a chair seat's top above its floor.
pub const SEAT_Z: Num = Float(1.2);
/// render_plan.py:299 `PEDESTAL_W`: a pedestal's side.
pub const PEDESTAL_W: Num = Float(1.6);
/// render_plan.py:300 `HOOD_Z`: a hood body's span above its floor.
pub const HOOD_Z: [Num; 2] = floats([8.2, 12.2]);
/// render_plan.py:301 `HOOD_RING_T`: the hood's brass ring.
pub const HOOD_RING_T: Num = Float(0.4);
/// render_plan.py:302 `COUNTER_Z`: counter height.
pub const COUNTER_Z: Num = Float(3.6);
/// render_plan.py:307 `KITCHEN_COUNTER_H`: the kitchen counter wall and butcher-case top.
pub const KITCHEN_COUNTER_H: Num = Int(4);
/// render_plan.py:308 `DJ_PLINTH`: the DJ booth's plinth.
pub const DJ_PLINTH: Num = Int(1);
/// render_plan.py:309 `SPEAKER_H`: a tall speaker slab's height.
pub const SPEAKER_H: Num = Int(12);
/// render_plan.py:310 `RAFT_T`: a raft's thickness.
pub const RAFT_T: Num = Int(1);
/// render_plan.py:311 `RAFT_REVEAL`: raft cut-out edge to the face of a column it wraps.
pub const RAFT_REVEAL: Num = Int(2);
/// render_plan.py:312 `VENT_W`: a terrace vent along the table axis.
pub const VENT_W: Num = Float(0.9);
/// render_plan.py:313 `VENT_INSET`: vent end to table end.
pub const VENT_INSET: Num = Float(0.6);
/// render_plan.py:314 `VENT_Z`: a vent's underside above the floor.
pub const VENT_Z: Num = Float(3.0);
/// render_plan.py:315 `VENT_T`: a vent's thickness.
pub const VENT_T: Num = Float(0.5);
/// render_plan.py:316 `FIN_STEP`: the facade fin pitch.
pub const FIN_STEP: Num = Int(6);
/// render_plan.py:317 `FIN_DEPTH`: a fin's depth.
pub const FIN_DEPTH: Num = Float(3.2);
/// render_plan.py:318 `FIN_ANGLE`: every fin's plan yaw off its facade's outward normal.
pub const FIN_ANGLE: Num = Int(-25);
/// render_plan.py:321 `PAVING`: the portal paving grid.
pub const PAVING: Num = Int(8);
/// render_plan.py:322 `SLAT_PITCH`: the portal soffit's oak slats.
pub const SLAT_PITCH: Num = Int(2);
/// render_plan.py:323 `SLAT_DEPTH`: a slat's depth.
pub const SLAT_DEPTH: Num = Float(1.6);
/// render_plan.py:324 `BALUSTRADE_INSET`: the portal-end glass balustrade from the plate edge.
pub const BALUSTRADE_INSET: Num = Float(0.8);
/// render_plan.py:325 `BALUSTRADE_H`: the glass balustrades' height.
pub const BALUSTRADE_H: Num = Float(3.5);
/// render_plan.py:326 `PANEL_OFFSET`: parked sliding panels inside the glass line.
pub const PANEL_OFFSET: Num = Float(1.2);

lazy! {
    /// render_plan.py:239 `COMMUNAL`: the communal grill counter north of the core.
    COMMUNAL: [Num; 4] = [Int(44), Int(181), Int(128), 181 + TABLE_DEPTH];
    /// render_plan.py:244 `WALK_UNDER_LANE`: the lower floor's primary route under the west flight.
    WALK_UNDER_LANE: [[Num; 2]; 3] = [
        [py::sum(BAR_DOOR.iter().copied()) / 2, BAR_GLASS[3] + CLEAR_PRIMARY / 2],
        [py::sum(BAR_DOOR.iter().copied()) / 2, ARRIVAL_LOWER[1]],
        *ARRIVAL_LOWER,
    ];
    /// render_plan.py:248 `STAFF_LANE_X`: the staff route's lane between the west room fronts and the core.
    STAFF_LANE_X: Num = (WEST_ROOM_X + CORE[0]) / 2;
    /// render_plan.py:249 `STAFF_LANE_Y`: its leg along the communal counter's south lane.
    STAFF_LANE_Y: Num = (CORE[3] + COMMUNAL[1] - COMMUNAL_STOOL_SET - STOOL_HALF) / 2;
    /// render_plan.py:251 `STAFF_ROUTE`: the lower floor's staff route, service lift to bar door.
    STAFF_ROUTE: [[Num; 2]; 5] = [
        [py::sum(SVC_DOOR_LOWER.iter().copied()) / 2, CORE[3] + CLEAR_AISLE / 2],
        [py::sum(SVC_DOOR_LOWER.iter().copied()) / 2, *STAFF_LANE_Y],
        [*STAFF_LANE_X, *STAFF_LANE_Y],
        [*STAFF_LANE_X, BAR_GLASS[3] + CLEAR_AISLE],
        [py::sum(BAR_DOOR.iter().copied()) / 2, BAR_GLASS[3] + CLEAR_AISLE],
    ];
    /// render_plan.py:266 `NOOK_DISPLAYS`: the display pieces framing the UMBRA bookcase door.
    NOOK_DISPLAYS: [[Num; 4]; 2] = [
        [
            INT_X - NOOK_DISPLAY_D,
            UMBRA_DOOR[1] + NOOK_DISPLAY_SET,
            INT_X,
            UMBRA_DOOR[1] + NOOK_DISPLAY_SET + NOOK_DISPLAY_L,
        ],
        [
            INT_X - NOOK_DISPLAY_D,
            UMBRA_DOOR[0] - NOOK_DISPLAY_SET - NOOK_DISPLAY_L,
            INT_X,
            UMBRA_DOOR[0] - NOOK_DISPLAY_SET,
        ],
    ];
    /// render_plan.py:271 `NOOK_RUG`: the rug before the bookcase.
    NOOK_RUG: [Num; 4] = [INT_X - CLEAR_PRIMARY, NOOK_DISPLAYS[1][1], INT_X, NOOK_DISPLAYS[0][3]];
    /// render_plan.py:273 `NOOK_BENCH`: the waiting bench along the bar-lounge wall.
    NOOK_BENCH: [Num; 4] = [
        INT_X - CHAIR_DEPTH,
        NOOK_DISPLAYS[0][3] + CLEAR_AISLE,
        INT_X,
        NOOK_DISPLAYS[0][3] + CLEAR_AISLE + 3 * SEAT_PITCH,
    ];
    /// render_plan.py:280 `AGING_CABINET_L`: the dry-aging cabinet's length along the wall.
    AGING_CABINET_L: Num = 2 * SEAT_PITCH;
    /// render_plan.py:290 `HWA_INLAY_S`: the stair-foot floor inlay's side.
    HWA_INLAY_S: Num = LOWER_TILE / 2;
    /// render_plan.py:303 `BAR_SEAT_Z`: a bar stool's seat.
    BAR_SEAT_Z: Num = COUNTER_Z - (TABLE_TOP_Z + TABLE_TOP_T - SEAT_Z);
    /// render_plan.py:305 `FOOTREST_Z`: the bar foot rail.
    FOOTREST_Z: Num = COUNTER_Z - (TABLE_TOP_Z + TABLE_TOP_T);
}
