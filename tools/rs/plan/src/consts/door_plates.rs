//! render_plan.py's private-room coat racks, door plates, exit signs, hood rods and room downlights (lines 1180 to
//! 1325).

use super::core_kitchen::FIRE_DOOR_LOWER;
use super::furniture::{HWA_OPEN_TABLES, HWA_PIECE_GAP, SEAT_PITCH};
use super::hwa_extras::{FACE_E, FACE_N, FACE_S, ROOM_COAT_RACK};
use super::hwa_seating::{
    NORTH_EXTRA_SCREEN_DOORS, NORTH_ROOM_EXTRA_TABLES, NORTH_SCREEN_DOORS, WEST_PLATFORM_ROOM, WEST_RESTROOM_ROOM,
    WEST_ROOM_TABLES, WEST_SCREEN_DOORS, WEST_SOBAN, index,
};
use super::lazy;
use super::levels::ARRIVAL_LOWER;
use super::lower::{
    NORTH_ROOM_TABLE_Y, NORTH_ROOM_Y, NORTH_ROOMS, ROOM_OPEN_INSET, ROOM_WALL, WEST_ROOM_TABLE_X, WEST_ROOM_X,
    WEST_ROOMS,
};
use super::settled::{BAR_DOOR, BAR_GLASS, CLEAR_PRIMARY, CORE, VOID};
use crate::num::{Float, Int, Num, ints};
use crate::py;

/// render_plan.py:1201 `BOOKABLE_NORTH_ROOMS`: the north rooms (0-based) the host desk books.
pub const BOOKABLE_NORTH_ROOMS: [Num; 4] = ints([0, 1, 2, 3]);
/// render_plan.py:1204 `BOOKABLE_WEST_ROOMS`: the west rooms (0-based) it books.
pub const BOOKABLE_WEST_ROOMS: [Num; 1] = [WEST_PLATFORM_ROOM];
/// render_plan.py:1205 `DOOR_PLATE_GAP`: a door plate's ends to its gap's jamb and its run's far end.
pub const DOOR_PLATE_GAP: Num = Float(0.3);
/// render_plan.py:1207 `DOOR_PLATE_T`: the plate's plan reserve proud of its front's corridor face.
pub const DOOR_PLATE_T: Num = Float(0.1);
/// render_plan.py:1295 `HWA_EXIT_SIGN_SET`: an exit sign hangs this far out from its doorway's wall line.
pub const HWA_EXIT_SIGN_SET: Num = HWA_PIECE_GAP;

/// render_plan.py:1180 `coat_rack`: a room's coat rack beside the walk-in gap d0..d1 of the screen opening o0..o1,
/// as (along the opening (a0, a1), across it (c0, c1)); `face` is the screen's room face, the room on its `inward`
/// side (+1 or -1).
#[must_use]
pub fn coat_rack(o0: Num, o1: Num, d0: Num, d1: Num, face: Num, inward: Num) -> ([Num; 2], [Num; 2]) {
    let (s, g) = (ROOM_COAT_RACK, HWA_PIECE_GAP);
    let a = if d0 - o0 >= o1 - d1 {
        [d1 + g, d1 + g + s]
    } else {
        [d0 - g - s, d0 - g]
    };
    let mut c = [face + inward * g, face + inward * (g + s)];
    c.sort_by(py::order);
    (a, c)
}

/// One screen run beside a walk-in gap (render_plan.py `door_runs`' tuples): (r0, r1, side, gap).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct DoorRun {
    /// The run's low end.
    pub r0: Num,
    /// Its high end.
    pub r1: Num,
    /// -1 below the gap, +1 above it.
    pub side: Num,
    /// The gap (d0, d1).
    pub gap: [Num; 2],
}

/// render_plan.py:1213 `door_runs`: for each walk-in gap of a front's opening o0..o1 (in order), the longer screen run
/// beside it (the lower on a tie), which carries the room's door plate.
#[must_use]
pub fn door_runs(o0: Num, o1: Num, gaps: &[[Num; 2]]) -> Vec<DoorRun> {
    gaps.iter()
        .enumerate()
        .map(|(k, &[d0, d1])| {
            let lo = if k > 0 { gaps[k - 1][1] } else { o0 };
            let hi = gaps.get(k + 1).map_or(o1, |g| g[0]);
            if d0 - lo >= hi - d1 {
                DoorRun {
                    r0: lo,
                    r1: d0,
                    side: Int(-1),
                    gap: [d0, d1],
                }
            } else {
                DoorRun {
                    r0: d1,
                    r1: hi,
                    side: Int(1),
                    gap: [d0, d1],
                }
            }
        })
        .collect()
}

/// render_plan.py:1226 `_north_gaps`: north room i's walk-in gaps in order.
#[must_use]
pub fn north_gaps(i: usize) -> Vec<[Num; 2]> {
    let mut gaps = vec![NORTH_SCREEN_DOORS[i]];
    gaps.extend(
        NORTH_ROOM_EXTRA_TABLES
            .iter()
            .zip(NORTH_EXTRA_SCREEN_DOORS.iter())
            .filter(|(t, _)| index(t[0]) == i)
            .map(|(_, dr)| *dr),
    );
    gaps.sort_by(|a, b| py::order_seq(a, b));
    gaps
}

/// render_plan.py:1244 `_plate_span`: a door plate's span along its front, DOOR_PLATE_GAP from the gap's jamb.
#[must_use]
pub fn plate_span(r0: Num, r1: Num, side: Num) -> [Num; 2] {
    let w = *DOOR_PLATE_W;
    if side < 0 {
        let a = r1 - DOOR_PLATE_GAP;
        [py::round_to(a - w, 2), py::round_to(a, 2)]
    } else {
        let a = r0 + DOOR_PLATE_GAP;
        [py::round_to(a, 2), py::round_to(a + w, 2)]
    }
}

/// render_plan.py:1250 `_north_recess`: the depth of the recess a north-front span looks onto, or `None` on the open
/// lane.
#[must_use]
pub fn north_recess(a0: Num, _a1: Num) -> Option<Num> {
    (a0 < WEST_ROOM_X).then(|| NORTH_ROOM_Y - WEST_ROOMS[WEST_ROOMS.len() - 1][1])
}

/// A spot's kind (render_plan.py `_plate_spot`'s `"screen"` and `"stub"`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SpotKind {
    /// On the screen run.
    Screen,
    /// On the solid wall stub at the opening's other end.
    Stub,
}

impl SpotKind {
    /// The Python's name for it.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Screen => "screen",
            Self::Stub => "stub",
        }
    }
}

/// Where a booked room's door plate goes (render_plan.py `_plate_spot`'s tuples).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlateSpot {
    /// The plate's span along its front.
    pub a0: Num,
    /// Its high end.
    pub a1: Num,
    /// The run or stub it is on.
    pub span: [Num; 2],
    /// -1 or +1, as [`DoorRun::side`] (flipped on a stub).
    pub side: Num,
    /// Screen or stub.
    pub kind: SpotKind,
    /// The gap's edge nearest it.
    pub jamb: Num,
}

/// render_plan.py:1256 `_plate_spot`: the door plate for a gap's run in the opening o0..o1 of a front whose wall stubs
/// reach out to w0..w1: on the screen run, unless the span looks onto a recess (`recess`) shallower than a primary
/// route, then on the stub at the opening's other end. (The Python's stub-length assert is a test here.)
#[must_use]
pub fn plate_spot(run: &DoorRun, o0: Num, o1: Num, w0: Num, w1: Num, recess: fn(Num, Num) -> Option<Num>) -> PlateSpot {
    let [d0, d1] = run.gap;
    let [a0, a1] = plate_span(run.r0, run.r1, run.side);
    let depth = recess(a0, a1);
    if depth.is_none_or(|d| d >= CLEAR_PRIMARY) {
        let jamb = if run.side < 0 { d0 } else { d1 };
        return PlateSpot {
            a0,
            a1,
            span: [run.r0, run.r1],
            side: run.side,
            kind: SpotKind::Screen,
            jamb,
        };
    }
    let w = *DOOR_PLATE_W;
    let (span, a0, a1, jamb) = if run.side < 0 {
        (
            [o1, w1],
            py::round_to(o1 + DOOR_PLATE_GAP, 2),
            py::round_to(o1 + DOOR_PLATE_GAP + w, 2),
            d1,
        )
    } else {
        (
            [w0, o0],
            py::round_to(o0 - DOOR_PLATE_GAP - w, 2),
            py::round_to(o0 - DOOR_PLATE_GAP, 2),
            d0,
        )
    };
    PlateSpot {
        a0,
        a1,
        span,
        side: -run.side,
        kind: SpotKind::Stub,
        jamb,
    }
}

/// No recess: `_plate_spot`'s default `recess`.
#[must_use]
pub fn no_recess(_a0: Num, _a1: Num) -> Option<Num> {
    None
}

lazy! {
    /// render_plan.py:1192 `ROOM_COAT_RACKS`: one standing coat rack per private room (none in the restroom room).
    ROOM_COAT_RACKS: Vec<[Num; 4]> = NORTH_ROOMS
        .iter()
        .zip(NORTH_SCREEN_DOORS.iter())
        .map(|(&[x0, x1, _], &[d0, d1])| {
            coat_rack(x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET, d0, d1, NORTH_ROOM_Y + ROOM_WALL, Int(1))
        })
        .map(|(a, c)| [a[0], c[0], a[1], c[1]])
        .chain(
            WEST_ROOMS
                .iter()
                .zip(WEST_SCREEN_DOORS.iter())
                .zip(0i64..)
                .filter(|(_, k)| *k != WEST_RESTROOM_ROOM)
                .map(|((&[y0, y1], &[d0, d1]), _)| {
                    coat_rack(y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET, d0, d1, WEST_ROOM_X - ROOM_WALL, Int(-1))
                })
                .map(|(a, c)| [c[0], a[0], c[1], a[1]]),
        )
        .collect();
    /// render_plan.py:1232 `_door_runs_north`: each north room's door runs.
    _DOOR_RUNS_NORTH: Vec<Vec<DoorRun>> = NORTH_ROOMS
        .iter()
        .enumerate()
        .map(|(i, &[x0, x1, _])| door_runs(x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET, &north_gaps(i)))
        .collect();
    /// render_plan.py:1234 `_door_runs_west`: each west room's door runs.
    _DOOR_RUNS_WEST: Vec<Vec<DoorRun>> = WEST_ROOMS
        .iter()
        .enumerate()
        .map(|(k, &[y0, y1])| door_runs(y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET, &[WEST_SCREEN_DOORS[k]]))
        .collect();
    /// render_plan.py:1236 `DOOR_PLATE_W`: a door plate's width, what the shortest booked run holds.
    DOOR_PLATE_W: Num = {
        let runs = BOOKABLE_NORTH_ROOMS
            .iter()
            .map(|&i| &_DOOR_RUNS_NORTH[index(i)])
            .chain(BOOKABLE_WEST_ROOMS.iter().map(|&k| &_DOOR_RUNS_WEST[index(k)]));
        let lengths: Vec<Num> = runs.flatten().map(|r| r.r1 - r.r0).collect();
        py::min_from(lengths[0], lengths[1..].iter().copied()) - 2 * DOOR_PLATE_GAP
    };
    /// render_plan.py:1278 `_DOOR_SPOTS_NORTH`: each north room's plate spots (none for a room not booked).
    _DOOR_SPOTS_NORTH: Vec<Vec<PlateSpot>> = NORTH_ROOMS
        .iter()
        .zip(_DOOR_RUNS_NORTH.iter())
        .zip(0i64..)
        .map(|((&[x0, x1, _], runs), i)| {
            if !BOOKABLE_NORTH_ROOMS.contains(&Int(i)) {
                return Vec::new();
            }
            runs.iter()
                .map(|run| {
                    let (o0, o1) = (x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET);
                    plate_spot(run, o0, o1, x0 + ROOM_WALL, x1 - ROOM_WALL, north_recess)
                })
                .collect()
        })
        .collect();
    /// render_plan.py:1282 `_DOOR_SPOTS_WEST`: each west room's plate spots.
    _DOOR_SPOTS_WEST: Vec<Vec<PlateSpot>> = WEST_ROOMS
        .iter()
        .zip(_DOOR_RUNS_WEST.iter())
        .zip(0i64..)
        .map(|((&[y0, y1], runs), k)| {
            if !BOOKABLE_WEST_ROOMS.contains(&Int(k)) {
                return Vec::new();
            }
            runs.iter()
                .map(|run| {
                    let (o0, o1) = (y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET);
                    plate_spot(run, o0, o1, y0 + ROOM_WALL, y1 - ROOM_WALL, no_recess)
                })
                .collect()
        })
        .collect();
    /// render_plan.py:1286 `NORTH_DOOR_PLATES`: per north room, one plate (x0, y0, x1, y1, face) by each gap.
    NORTH_DOOR_PLATES: Vec<Vec<[Num; 5]>> = _DOOR_SPOTS_NORTH
        .iter()
        .map(|spots| spots.iter().map(|s| [s.a0, NORTH_ROOM_Y - DOOR_PLATE_T, s.a1, NORTH_ROOM_Y, FACE_S]).collect())
        .collect();
    /// render_plan.py:1292 `WEST_DOOR_PLATES`: per west room, as NORTH_DOOR_PLATES on the east face.
    WEST_DOOR_PLATES: Vec<Vec<[Num; 5]>> = _DOOR_SPOTS_WEST
        .iter()
        .map(|spots| spots.iter().map(|s| [WEST_ROOM_X, s.a0, WEST_ROOM_X + DOOR_PLATE_T, s.a1, FACE_E]).collect())
        .collect();
    /// render_plan.py:1296 `HWA_EXIT_SIGNS`: (x, y, yaw) exit signs at HWA lower's ways out.
    HWA_EXIT_SIGNS: [[Num; 3]; 3] = [
        [py::sum(FIRE_DOOR_LOWER) / 2, CORE[3] + HWA_EXIT_SIGN_SET, FACE_N],
        [ARRIVAL_LOWER[0], VOID[3] + HWA_EXIT_SIGN_SET, FACE_N],
        [py::sum(BAR_DOOR.iter().copied()) / 2, BAR_GLASS[3] - HWA_EXIT_SIGN_SET, FACE_S],
    ];
    /// render_plan.py:1303 `HWA_HOOD_RODS`: where HWA lower's hood rods meet the ceiling.
    HWA_HOOD_RODS: Vec<[Num; 2]> = NORTH_ROOMS
        .iter()
        .map(|r| [r[2], NORTH_ROOM_TABLE_Y])
        .chain(NORTH_ROOM_EXTRA_TABLES.iter().map(|t| [t[1], NORTH_ROOM_TABLE_Y]))
        .chain(WEST_ROOM_TABLES.iter().flatten().map(|&y| [WEST_ROOM_TABLE_X, y]))
        .chain([[(WEST_SOBAN[0] + WEST_SOBAN[2]) / 2, (WEST_SOBAN[1] + WEST_SOBAN[3]) / 2]])
        .chain(HWA_OPEN_TABLES)
        .collect();
    /// render_plan.py:1317 `_west_room_rods`: (y, ...) per west room, its hood rods.
    _WEST_ROOM_RODS: Vec<Vec<Num>> = WEST_ROOMS
        .iter()
        .map(|&[y0, y1]| {
            py::sorted(
                HWA_HOOD_RODS
                    .iter()
                    .filter(|&&[x, y]| x < WEST_ROOM_X && y0 < y && y < y1)
                    .map(|p| p[1])
                    .collect(),
            )
        })
        .collect();
    /// render_plan.py:1319 `ROOM_DOWNLIGHTS`: the private rooms' hidden downlights.
    ROOM_DOWNLIGHTS: Vec<[Num; 2]> = NORTH_ROOMS
        .iter()
        .map(|r| [r[2] + SEAT_PITCH, NORTH_ROOM_TABLE_Y])
        .chain(NORTH_ROOM_EXTRA_TABLES.iter().map(|t| [t[1] - SEAT_PITCH, NORTH_ROOM_TABLE_Y]))
        .chain(
            _WEST_ROOM_RODS
                .iter()
                .zip(0i64..)
                .filter(|(_, k)| *k != WEST_RESTROOM_ROOM)
                .filter_map(|(ys, _)| Some([WEST_ROOM_TABLE_X, py::round_to((*ys.first()? + *ys.last()?) / 2, 2)])),
        )
        .collect();
}

#[cfg(test)]
mod tests {
    use super::*;

    /// render_plan.py:1274's assert: a stub holds its plate, DOOR_PLATE_GAP clear of both ends.
    #[test]
    fn every_stub_holds_its_plate() {
        let gap = DOOR_PLATE_GAP.f();
        for s in _DOOR_SPOTS_NORTH.iter().chain(_DOOR_SPOTS_WEST.iter()).flatten() {
            if s.kind == SpotKind::Stub {
                assert!(s.span[0].f() + gap <= s.a0.f() + 1e-6 && s.a1.f() <= s.span[1].f() - gap + 1e-6);
            }
        }
    }
}
