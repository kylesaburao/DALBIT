//! render_plan.py's shape helpers that its constants call (lines 803 to 1001): channel cubes, a table's footprint,
//! raft cut-outs, the VIP rail, the pit rail, a pitch row of seats and a screen's walk-in gap. Each takes and gives
//! [`Num`]s as the Python does, so a result keeps the Python's int or float.

use super::furniture::{CHAIR_DEPTH, CHAIR_GAP, RAFT_REVEAL, SEAT_PITCH, TABLE_DEPTH, TABLE_DEPTH_SMALL};
use super::lower::{PIT_RAIL_GAP, SCREEN_DOOR, VIP_GAP, VIP_LEDGE, VIP_RAIL_T};
use super::settled::{CHANNEL_CUBE, CHANNEL_CUBE_INSET, CHANNEL_CUBE_Y, CLUB_AXIS_Y, COL_R, COLS, DANCE};
use crate::num::{Int, Num};
use crate::py;

/// A table's chaired long sides (`sides`): the +y side (+x turned), then the -y side (-x).
pub type Sides = (bool, bool);
/// Both long sides chaired: `table_bbox`'s default.
pub const BOTH_SIDES: Sides = (true, true);

/// render_plan.py:803 `channel_cubes`: the stone cube rects (x0, y0, x1, y1) of one water channel.
#[must_use]
pub fn channel_cubes(ch: &[Num; 4]) -> Vec<[Num; 4]> {
    let (a, c) = (ch[0], ch[2]);
    CHANNEL_CUBE_Y
        .iter()
        .map(|&yy| {
            [
                a + CHANNEL_CUBE_INSET,
                yy - CHANNEL_CUBE / 2,
                c - CHANNEL_CUBE_INSET,
                yy + CHANNEL_CUBE / 2,
            ]
        })
        .collect()
}

/// render_plan.py:813 `table_bbox`: a grill table's footprint with its chairs (`seats` 4 or 6; `rot` turns the long
/// axis north-south).
#[must_use]
pub fn table_bbox(cx: Num, cy: Num, rot: bool, sides: Sides, seats: Num) -> [Num; 4] {
    let per = seats.floordiv(2);
    let length = SEAT_PITCH * per;
    let depth = if per == 3 { TABLE_DEPTH } else { TABLE_DEPTH_SMALL };
    let (w, h) = if rot { (depth, length) } else { (length, depth) };
    let reach = CHAIR_GAP + CHAIR_DEPTH;
    let side = |chaired: bool| if chaired { reach } else { Int(0) };
    if rot {
        return [
            cx - w / 2 - side(sides.1),
            cy - h / 2,
            cx + w / 2 + side(sides.0),
            cy + h / 2,
        ];
    }
    [
        cx - w / 2,
        cy - h / 2 - side(sides.1),
        cx + w / 2,
        cy + h / 2 + side(sides.0),
    ]
}

/// render_plan.py:912 `raft_cutouts`: square cut-outs in a raft round every ring column whose circle lies inside it,
/// RAFT_REVEAL clear of the column face.
#[must_use]
pub fn raft_cutouts(r: &[Num; 4]) -> Vec<[Num; 4]> {
    let [x0, y0, x1, y1] = *r;
    let h = COL_R + RAFT_REVEAL;
    COLS.iter()
        .filter(|&&[px, py]| x0 <= px - COL_R && px + COL_R <= x1 && y0 <= py - COL_R && py + COL_R <= y1)
        .map(|&[px, py]| [px - h, py - h, px + h, py + h])
        .collect()
}

/// render_plan.py:970 `vip_rails`: the VIP rail strips outside the ledge on its north, west and east edges, open
/// only at VIP_GAP.
#[must_use]
pub fn vip_rails() -> [[Num; 4]; 4] {
    let [x0, y0, x1, y1] = *VIP_LEDGE;
    let t = VIP_RAIL_T;
    [
        [x0 - t, y0, x0, y1 + t],
        [x1, y0, x1 + t, y1 + t],
        [x0, y1, VIP_GAP[0], y1 + t],
        [VIP_GAP[1], y1, x1, y1 + t],
    ]
}

/// render_plan.py:978 `pit_rail_segments`: the dance pit's rim rail as (x0, y0, x1, y1) lines, less its step
/// openings; the east side, facing the DJ, has none.
#[must_use]
pub fn pit_rail_segments() -> [[Num; 4]; 6] {
    let [px0, py0, px1, py1] = DANCE;
    let (cx_mid, h) = ((px0 + px1) / 2, PIT_RAIL_GAP / 2);
    [
        [px0, py0, px0, CLUB_AXIS_Y - h],
        [px0, CLUB_AXIS_Y + h, px0, py1],
        [px0, py1, cx_mid - h, py1],
        [cx_mid + h, py1, px1, py1],
        [px0, py0, cx_mid - h, py0],
        [cx_mid + h, py0, px1, py0],
    ]
}

/// render_plan.py:991 `pitch_row`: the centres of as many seats as fit along a0..a1 at the pitch, centred on the run.
#[must_use]
pub fn pitch_row(a0: Num, a1: Num, pitch: Num) -> Vec<Num> {
    let n = py::int((a1 - a0).floordiv(pitch));
    let first = (a0 + a1) / 2 - (n - 1) * pitch / 2;
    py::upto(n).into_iter().map(|i| first + i * pitch).collect()
}

/// render_plan.py:998 `screen_door`: the SCREEN_DOOR-wide walk-in gap of a room's screen opening a0..a1, centred on
/// the table, kept inside.
#[must_use]
pub fn screen_door(a0: Num, a1: Num, centre: Num) -> [Num; 2] {
    let lo = py::min(py::max(centre - SCREEN_DOOR / 2, a0), a1 - SCREEN_DOOR);
    [lo, lo + SCREEN_DOOR]
}
