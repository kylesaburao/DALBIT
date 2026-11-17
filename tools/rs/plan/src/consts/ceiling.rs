//! render_plan.py's HWA lower ceiling services (lines 1326 to 1371): the walls the services keep clear of, the plan
//! distance to the nearest point, rect or circle, and the services on the slate tiles' centres.

use super::door_plates::{HWA_EXIT_SIGNS, HWA_HOOD_RODS, ROOM_DOWNLIGHTS};
use super::furniture::SEAT_PITCH;
use super::hwa_extras::HWA_DUCT;
use super::hwa_seating::{HWA_DOWN_SEATING, HWA_DOWN_WALK, WEST_RESTROOM_ROOM, index};
use super::lazy;
use super::lower::{LOWER_TILE, LOWER_WALL, NORTH_ROOM_Y, NORTH_ROOMS, ROOM_WALL, WEST_ROOM_X, WEST_ROOMS};
use super::settled::{BAR_GLASS, COL_R, COLS, CORE, CROSS, CROSS_ARM, CROSS_SPAN, INT_X, PLATE, VOID};
use crate::num::{Float, Int, Num};
use crate::py;

/// HWA lower's walls in plan for the ceiling services' spacing: rects (x0, y0, x1, y1) and circles (x, y, r).
pub type Walls = (Vec<[Num; 4]>, Vec<[Num; 3]>);

/// render_plan.py:1331 `hwa_ceiling_walls`: HWA lower's walls, glass, core, stair void, columns and the duct.
#[must_use]
pub fn hwa_ceiling_walls() -> Walls {
    let (wi, rw, ny, wx) = (LOWER_WALL[1], ROOM_WALL, NORTH_ROOM_Y, WEST_ROOM_X);
    let mut rects = vec![CORE, VOID, *HWA_DUCT, [INT_X, Int(0), PLATE, PLATE]];
    for &[a, b, _] in NORTH_ROOMS.iter() {
        rects.extend([
            [a, ny, a + rw, PLATE - wi],
            [b - rw, ny, b, PLATE - wi],
            [a, ny, b, ny + rw],
        ]);
    }
    for &[b, d] in &WEST_ROOMS {
        rects.extend([[wi, b, wx, b + rw], [wi, d - rw, wx, d], [wx - rw, b, wx, d]]);
    }
    let [gx0, gy0, gx1, gy1] = *BAR_GLASS;
    rects.extend([[gx0, gy0, gx0, gy1], [gx1, gy0, gx1, gy1], [gx0, gy1, gx1, gy1]]);
    let (a, b) = (*CROSS_ARM / 2, CROSS_SPAN / 2);
    rects.extend([
        [CROSS[0] - a, CROSS[1] - b, CROSS[0] + a, CROSS[1] + b],
        [CROSS[0] - b, CROSS[1] - a, CROSS[0] + b, CROSS[1] + a],
    ]);
    (rects, COLS.iter().map(|&[x, y]| [x, y, COL_R]).collect())
}

/// render_plan.py:1348 `overhead_gap`: the plan distance from (x, y) to the nearest of the points, rects and circles
/// (0 inside one).
#[must_use]
pub fn overhead_gap(x: Num, y: Num, points: &[[Num; 2]], walls: &Walls) -> f64 {
    let zero = Int(0);
    let d = points
        .iter()
        .map(|&[qx, qy]| py::dist((x, y), (qx, qy)))
        .chain(walls.0.iter().map(|&[x0, y0, x1, y1]| {
            py::hypot(
                py::max_from(x0 - x, [zero, x - x1]),
                py::max_from(y0 - y, [zero, y - y1]),
            )
        }))
        .chain(
            walls
                .1
                .iter()
                .map(|&[cx, cy, r]| py::max(0.0, py::dist((x, y), (cx, cy)) - r).f()),
        );
    d.fold(f64::INFINITY, f64::min)
}

/// render_plan.py:1326 `HWA_CEILING_CLEAR`: the least plan distance from a ceiling service or an exit sign to a
/// downlight, a hood rod, the duct or a wall.
pub static HWA_CEILING_CLEAR: std::sync::LazyLock<Num> = std::sync::LazyLock::new(|| SEAT_PITCH / 2);

lazy! {
    /// render_plan.py:1356 `_overhead`: the downlights, hood rods and exit signs the services keep clear of (with
    /// render_plan.py:1359's `_overhead += ROOM_DOWNLIGHTS`).
    _OVERHEAD: Vec<[Num; 2]> = HWA_DOWN_SEATING
        .iter()
        .chain(HWA_DOWN_WALK.iter())
        .chain(HWA_HOOD_RODS.iter())
        .copied()
        .chain(HWA_EXIT_SIGNS.iter().map(|s| [s[0], s[1]]))
        .chain(ROOM_DOWNLIGHTS.iter().copied())
        .collect();
    /// render_plan.py:1361 `_walls`: HWA lower's walls (hwa_ceiling_walls).
    _WALLS: Walls = hwa_ceiling_walls();
    /// render_plan.py:1362 `_tiles`: the slate tiles' centre lines.
    _TILES: Vec<Num> = py::upto(PLATE.floordiv(LOWER_TILE)).into_iter().map(|k| LOWER_TILE / 2 + k * LOWER_TILE).collect();
    /// render_plan.py:1363 `_restroom`: the restroom room's rect.
    _RESTROOM: [Num; 4] = [
        LOWER_WALL[1],
        WEST_ROOMS[index(WEST_RESTROOM_ROOM)][0],
        WEST_ROOM_X,
        WEST_ROOMS[index(WEST_RESTROOM_ROOM)][1],
    ];
    /// render_plan.py:1364 `HWA_CEILING_SERVICES`: HWA lower's ceiling services over the slate tiles' centres.
    HWA_CEILING_SERVICES: Vec<[Num; 2]> = {
        let r = *_RESTROOM;
        _TILES
            .iter()
            .flat_map(|&y| _TILES.iter().map(move |&x| [x, y]))
            .filter(|&[x, y]| {
                LOWER_WALL[1] < x
                    && x < INT_X
                    && LOWER_WALL[1] < y
                    && y < PLATE - LOWER_WALL[1]
                    && !(r[0] < x && x < r[2] && r[1] < y && y < r[3])
                    && Float(overhead_gap(x, y, &_OVERHEAD, &_WALLS)) >= *HWA_CEILING_CLEAR
            })
            .collect()
    };
}
