//! render_plan.py's exported shapes and HWA lower's seating (lines 810 to 1083): the channel cubes, the raft
//! cut-outs, the pit rail, the stool rows, the private rooms' screen doors and tables, the west room's floor-seating
//! platform, HWA lower's downlights and the bookcase doors' parked leaves.

use super::furniture::{
    CHAIR_GAP, CHAIR_W, COMMUNAL, COMMUNAL_STOOL_PITCH, HWA_OPEN_TABLES, NOOK_BENCH, NOOK_RUG, SEAT_PITCH, SEAT_Z,
    TABLE_DEPTH_SMALL, TABLE_TOP_Z,
};
use super::layout::RAFTS;
use super::lazy;
use super::levels::{ARRIVAL_LOWER, STAIR_RISER};
use super::lower::{
    BAR_COUNTER, INT_WALL, LOUNGE_GROUPS, LOWER_TILE, LOWER_WALL, NORTH_ROOMS, PARTITION_T, ROOM_OPEN_INSET, ROOM_WALL,
    SERVICE_BAR, SERVICE_STOOL_PITCH, STOOL_PITCH, UMBRA_BAR, WEST_ROOM_TABLE_X, WEST_ROOM_X, WEST_ROOMS,
};
use super::settled::{
    BAR_GLASS, CHANNELS, CLEAR_AISLE, CLEAR_COLUMN, CLEAR_PRIMARY, CLUB_AXIS_Y, COL_R, CORE, CROSS, CROSS_SPAN, INT_X,
    PARTITION_Y, RING, SPEAK_DOOR, UMBRA_DOOR, VOID,
};
use super::shapes::{channel_cubes, pit_rail_segments, pitch_row, raft_cutouts, screen_door};
use crate::num::{Float, Int, Num};
use crate::py;

/// render_plan.py:1021 `WEST_PLATFORM_ROOM`: the west room (0-based) whose second table place is the floor-seating
/// platform.
pub const WEST_PLATFORM_ROOM: Num = Int(1);
/// render_plan.py:1024 `WEST_RESTROOM_ROOM`: the west room (0-based) that becomes the lower restroom pair.
pub const WEST_RESTROOM_ROOM: Num = Int(0);
/// render_plan.py:1030 `WEST_PLATFORM_RISE`: the platform's top above the room floor.
pub const WEST_PLATFORM_RISE: Num = STAIR_RISER;
/// render_plan.py:1040 `FLOOR_CUSHION`: a floor cushion's side.
pub const FLOOR_CUSHION: Num = CHAIR_W;
/// render_plan.py:1041 `FLOOR_CUSHION_H`: its height on the platform.
pub const FLOOR_CUSHION_H: Num = Float(0.5);

/// A 0-based Python index as a Rust one (the plan's indices are small and never negative).
#[must_use]
pub fn index(i: Num) -> usize {
    i.as_int().and_then(|k| usize::try_from(k).ok()).unwrap_or_default()
}

lazy! {
    /// render_plan.py:810 `CHANNEL_CUBES`: both channels' cubes.
    CHANNEL_CUBES: Vec<[Num; 4]> = CHANNELS.iter().flat_map(channel_cubes).collect();
    /// render_plan.py:920 `RAFT_CUTOUTS`: every raft's column cut-outs.
    RAFT_CUTOUTS: Vec<[Num; 4]> = RAFTS.iter().flat_map(raft_cutouts).collect();
    /// render_plan.py:988 `PIT_RAILS`: the dance pit's rim rail.
    PIT_RAILS: [[Num; 4]; 6] = pit_rail_segments();
    /// render_plan.py:1004 `BAR_STOOLS`: the glass bar's stool centres (x).
    BAR_STOOLS: Vec<Num> = pitch_row(BAR_COUNTER[0], BAR_COUNTER[2], STOOL_PITCH);
    /// render_plan.py:1005 `COMMUNAL_STOOLS`: the communal counter's stools (x), both sides.
    COMMUNAL_STOOLS: Vec<Num> = pitch_row(COMMUNAL[0], COMMUNAL[2], COMMUNAL_STOOL_PITCH);
    /// render_plan.py:1006 `UMBRA_STOOLS`: the UMBRA bar's stools (x).
    UMBRA_STOOLS: Vec<Num> = pitch_row(UMBRA_BAR[0], UMBRA_BAR[2], STOOL_PITCH);
    /// render_plan.py:1007 `SERVICE_STOOLS`: the ECLIPSE service bar's stools (y).
    SERVICE_STOOLS: Vec<Num> = pitch_row(SERVICE_BAR[1], SERVICE_BAR[3], SERVICE_STOOL_PITCH);
    /// render_plan.py:1008 `NORTH_SCREEN_DOORS`: each north room's walk-in gap.
    NORTH_SCREEN_DOORS: Vec<[Num; 2]> = NORTH_ROOMS
        .iter()
        .map(|&[a, b, tx]| screen_door(a + ROOM_OPEN_INSET, b - ROOM_OPEN_INSET, tx))
        .collect();
    /// render_plan.py:1009 `WEST_SCREEN_DOORS`: each west room's walk-in gap.
    WEST_SCREEN_DOORS: Vec<[Num; 2]> = WEST_ROOMS
        .iter()
        .map(|&[b, d]| screen_door(b + ROOM_OPEN_INSET, d - ROOM_OPEN_INSET, (b + d) / 2))
        .collect();
    /// render_plan.py:1010 `NORTH_ROOM_EXTRA_TABLES`: (room index, table x) a second table in the north room holding
    /// column B3.
    NORTH_ROOM_EXTRA_TABLES: Vec<[Num; 2]> = NORTH_ROOMS
        .iter()
        .zip(0i64..)
        .filter(|(r, _)| r[0] < RING[1] && RING[1] < r[1])
        .map(|(_, i)| [Int(i), RING[1] + COL_R + CLEAR_COLUMN + SEAT_PITCH])
        .collect();
    /// render_plan.py:1014 `NORTH_EXTRA_SCREEN_DOORS`: a second walk-in gap, on that table.
    NORTH_EXTRA_SCREEN_DOORS: Vec<[Num; 2]> = NORTH_ROOM_EXTRA_TABLES
        .iter()
        .map(|&[i, x]| {
            let r = NORTH_ROOMS[index(i)];
            screen_door(r[0] + ROOM_OPEN_INSET, r[1] - ROOM_OPEN_INSET, x)
        })
        .collect();
    /// render_plan.py:1016 `WEST_ROOM_TABLE_GAP`: between the unseated ends of a west room's two tables.
    WEST_ROOM_TABLE_GAP: Num = py::ceil(CLEAR_AISLE / SEAT_PITCH) * SEAT_PITCH;
    /// render_plan.py:1018 `_west_slots`: (y, y) per west room, its two table places.
    _WEST_SLOTS: Vec<[Num; 2]> = WEST_ROOMS
        .iter()
        .map(|&[b, d]| [Int(-1), Int(1)].map(|s| (b + d) / 2 + s * (2 * SEAT_PITCH + *WEST_ROOM_TABLE_GAP) / 2))
        .collect();
    /// render_plan.py:1026 `WEST_ROOM_TABLES`: (y, ...) per west room, its 4-seat grill tables.
    WEST_ROOM_TABLES: Vec<Vec<Num>> = _WEST_SLOTS
        .iter()
        .zip(0i64..)
        .map(|(ys, k)| {
            if k == WEST_RESTROOM_ROOM {
                Vec::new()
            } else if k == WEST_PLATFORM_ROOM {
                ys[..1].to_vec()
            } else {
                ys.to_vec()
            }
        })
        .collect();
    /// render_plan.py:1032 `WEST_PLATFORM`: the raised floor in place of the platform room's second table.
    WEST_PLATFORM: [Num; 4] = [
        LOWER_WALL[1],
        _WEST_SLOTS[index(WEST_PLATFORM_ROOM)][1] - SEAT_PITCH,
        WEST_ROOM_X - ROOM_WALL - CLEAR_AISLE,
        WEST_ROOMS[index(WEST_PLATFORM_ROOM)][1] - ROOM_WALL,
    ]
    .map(|c| py::round_to(c, 2));
    /// render_plan.py:1043 `SOBAN_Z`: the soban top's underside above the platform.
    SOBAN_Z: Num = py::round_to(FLOOR_CUSHION_H + TABLE_TOP_Z - SEAT_Z, 2);
    /// render_plan.py:1046 `WEST_SOBAN`: the low soban table on the platform.
    WEST_SOBAN: [Num; 4] = [
        WEST_ROOM_TABLE_X - TABLE_DEPTH_SMALL / 2,
        (WEST_PLATFORM[1] + WEST_PLATFORM[3]) / 2 - SEAT_PITCH,
        WEST_ROOM_TABLE_X + TABLE_DEPTH_SMALL / 2,
        (WEST_PLATFORM[1] + WEST_PLATFORM[3]) / 2 + SEAT_PITCH,
    ];
    /// render_plan.py:1051 `WEST_PLATFORM_CUSHIONS`: the floor cushions round the soban.
    WEST_PLATFORM_CUSHIONS: Vec<[Num; 2]> = [Int(-1), Int(1)]
        .into_iter()
        .flat_map(|s| {
            [Int(-1), Int(1)].map(|t| {
                [
                    (WEST_SOBAN[0] + WEST_SOBAN[2]) / 2 + s * (TABLE_DEPTH_SMALL / 2 + CHAIR_GAP + FLOOR_CUSHION / 2),
                    (WEST_SOBAN[1] + WEST_SOBAN[3]) / 2 + t * SEAT_PITCH / 2,
                ]
            })
        })
        .collect();
    /// render_plan.py:1057 `HWA_DOWN_PITCH`: the hidden downlights' pitch along the communal counter.
    HWA_DOWN_PITCH: Num = 3 * SEAT_PITCH;
    /// render_plan.py:1059 `HWA_DOWN_SEATING`: HWA lower's hidden downlights over its seating.
    HWA_DOWN_SEATING: Vec<[Num; 2]> = pitch_row(COMMUNAL[0], COMMUNAL[2], *HWA_DOWN_PITCH)
        .into_iter()
        .map(|x| [x, (COMMUNAL[1] + COMMUNAL[3]) / 2])
        .chain(LOUNGE_GROUPS)
        .chain(HWA_OPEN_TABLES.iter().map(|&[tx, ty]| [tx + SEAT_PITCH, ty]))
        .collect();
    /// render_plan.py:1065 `HWA_DOWN_WALK`: HWA lower's hidden downlights over its walkways.
    HWA_DOWN_WALK: Vec<[Num; 2]> = std::iter::once(*ARRIVAL_LOWER)
        .chain(pitch_row(VOID[1], VOID[3], LOWER_TILE).into_iter().map(|y| [VOID[2] + CLEAR_PRIMARY / 2, y]))
        .chain(pitch_row(VOID[0], VOID[2], LOWER_TILE).into_iter().map(|x| [x, BAR_GLASS[3] + CLEAR_PRIMARY / 2]))
        .chain([
            [(CORE[2] + CROSS[0] - CROSS_SPAN / 2) / 2, CROSS[1]],
            [(CORE[2] + CROSS[0] - CROSS_SPAN / 2) / 2, (CROSS[1] + CROSS_SPAN / 2 + CORE[3]) / 2],
            [INT_X - CLEAR_PRIMARY / 2, CLUB_AXIS_Y],
            [(NOOK_RUG[0] + NOOK_RUG[2]) / 2, (NOOK_RUG[1] + NOOK_RUG[3]) / 2],
            [INT_X - CLEAR_PRIMARY / 2, (NOOK_BENCH[1] + NOOK_BENCH[3]) / 2],
        ])
        .collect();
    /// render_plan.py:1080 `UMBRA_DOOR_LEAF`: the bar-lounge bookcase door's leaf, parked open into UMBRA.
    UMBRA_DOOR_LEAF: [Num; 4] = [INT_X + INT_WALL, UMBRA_DOOR[1], INT_X + 2 * INT_WALL, 2 * UMBRA_DOOR[1] - UMBRA_DOOR[0]];
    /// render_plan.py:1081 `SPEAK_DOOR_LEAF`: the ECLIPSE bookcase door's leaf, parked open into UMBRA.
    SPEAK_DOOR_LEAF: [Num; 4] = [SPEAK_DOOR[1], PARTITION_Y - PARTITION_T, 2 * SPEAK_DOOR[1] - SPEAK_DOOR[0], PARTITION_Y];
    /// render_plan.py:1082 `UMBRA_SPINE`: x, the 12-wide route along UMBRA's west wall.
    UMBRA_SPINE: [Num; 2] = [INT_X + INT_WALL, INT_X + INT_WALL + CLEAR_PRIMARY];
}
