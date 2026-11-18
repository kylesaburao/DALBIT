//! The main floor's dining (render_plan.py:2261 to 2493, brief 08 section 2 items 7 to 9): grill tables, booths,
//! benches, window ledges, the floor-seating platform and the service stations, drawn and registered zone by zone.

use crate::attrs;
use crate::consts::{
    BANQUETTE_DEPTH, BLACK, CHAIR_GAP, CLEAR_AISLE, COMMUNAL_STOOL_SET, DINING_BENCHES, DINING_BOOTHS,
    DINING_LEDGE_STOOLS, DINING_LEDGES, DINING_PLATFORM, DINING_SOBANS, EMBER, FACE_N, FACE_S, FLOOR_CUSHION, GRILL_R,
    HOOD_R, HOOD_R_SMALL, INK, OAK, OAK_LT, SEAT_PITCH, SIDES_HIGH, SIDES_LOW, STATIONS, STOOL_HALF, TABLE_DEPTH,
    TABLE_DEPTH_SMALL, WALNUT, WINDOW_LEDGE_D, WINDOW_LEDGE_REACH, booth_bbox,
};
use crate::draw::furniture::grill_table;
use crate::num::{Int, Num};
use crate::py;
use crate::registry::{Compass, Group, Kind, Level, Registry, TableOpts, front_point};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "dining_plan";
/// A soban's floor cushion colour.
const CUSHION: &str = "#efe7d8";

/// An integer operand of `&`; Python raises `TypeError` for a float.
fn bits(n: Num) -> i64 {
    match n {
        Num::Int(i) => i,
        Num::Float(_) => panic!("TypeError: unsupported operand type(s) for &: 'float' and 'int'"),
    }
}

/// Python's truthiness of a number.
fn truthy(n: Num) -> bool {
    n != 0
}

/// render_plan.py:2414 `window_ledge_box`: a window ledge with its stools as one registered footprint, and the
/// stools' centre line.
///
/// # Panics
/// When the ledge's face is not one of the four yaws, as the Python's dict lookup raises `KeyError`.
#[must_use]
pub fn window_ledge_box(r: &[Num; 5]) -> ([Num; 4], Num) {
    let [x0, y0, x1, y1, face] = *r;
    let s = *WINDOW_LEDGE_REACH - WINDOW_LEDGE_D;
    match Compass::from_yaw(face) {
        Compass::N => ([x0, y0, x1, y1 + s], y1 + COMMUNAL_STOOL_SET),
        Compass::S => ([x0, y0 - s, x1, y1], y0 - COMMUNAL_STOOL_SET),
        Compass::E => ([x0, y0, x1 + s, y1], x1 + COMMUNAL_STOOL_SET),
        Compass::W => ([x0 - s, y0, x1, y1], x0 - COMMUNAL_STOOL_SET),
    }
}

/// render_plan.py:2422 `soban_seats`: floor-cushion centres (x, y) on both long sides of a soban, CHAIR_GAP off it,
/// SEAT_PITCH apart.
#[must_use]
pub fn soban_seats(cx: Num, cy: Num, seats: Num, rot: bool) -> Vec<[Num; 2]> {
    let per = seats.floordiv(2);
    let off = (if per == 3 { TABLE_DEPTH } else { TABLE_DEPTH_SMALL }) / 2 + CHAIR_GAP + FLOOR_CUSHION / 2;
    let mut out = Vec::new();
    for s in [Int(1), Int(-1)] {
        for i in py::upto(per) {
            let a = (i - (per - 1) / 2) * SEAT_PITCH;
            out.push(if rot {
                [cx + s * off, cy + a]
            } else {
                [cx + a, cy + s * off]
            });
        }
    }
    out
}

/// render_plan.py:2434 `dining_plan`: draws and registers the given zones' grill tables ((target name, rows) pairs)
/// and, with `fittings`, the booths, benches, window ledges, platform and service stations.
pub fn dining_plan(reg: &mut Registry, v: &View, zones: &[(&str, &[[Num; 5]])], fittings: bool) -> Vec<String> {
    let mut out = Vec::new();
    for &(name, rows) in zones {
        for &[cx, cy, seats, rot, sides] in rows {
            let k = TableOpts {
                rot: truthy(rot),
                sides: (bits(sides) & bits(SIDES_HIGH) != 0, bits(sides) & bits(SIDES_LOW) != 0),
                seats,
                ..TableOpts::default()
            };
            out.extend(reg.table(v, Level::Main, name, cx, cy, k));
        }
    }
    if !fittings {
        return out;
    }
    for r in DINING_BENCHES.iter() {
        out.push(v.rect4(r, attrs![fill = OAK, stroke = INK, stroke_width = 1]));
        reg.reg(Level::Main, "dining bench", *r);
    }
    for &[cx, cy, seats, rot, mouth] in DINING_BOOTHS.iter() {
        let b = booth_bbox(cx, cy, seats, truthy(rot));
        let k = TableOpts {
            rot: truthy(rot),
            sides: (false, false),
            seats,
            ..TableOpts::default()
        };
        out.extend(grill_table(v, cx, cy, k));
        let d = BANQUETTE_DEPTH;
        let benches = if truthy(rot) {
            [[b[0], b[1], b[0] + d, b[3]], [b[2] - d, b[1], b[2], b[3]]]
        } else {
            [[b[0], b[1], b[2], b[1] + d], [b[0], b[3] - d, b[2], b[3]]]
        };
        for r in benches {
            out.push(v.rect4(&r, attrs![fill = OAK, stroke = INK, stroke_width = 1]));
        }
        reg.reg(Level::Main, "dining booth", b);
        let face = Compass::from_yaw(mouth);
        for _ in benches {
            // both benches are reached through the booth's open end
            let g = Group::of(FN).with("cx", cx).with("cy", cy);
            reg.target(Level::Main, "dining booth", &[front_point(&b, face, CLEAR_AISLE)], g);
        }
    }
    for (r, stools) in DINING_LEDGES.iter().zip(DINING_LEDGE_STOOLS.iter()) {
        let (bx, line) = window_ledge_box(r);
        out.push(v.rect4(&r[..4], attrs![fill = WALNUT, stroke = INK, stroke_width = 0.8]));
        for &a in stools {
            let (x, y) = if r[4] == FACE_N || r[4] == FACE_S {
                (a, line)
            } else {
                (line, a)
            };
            out.push(v.circle(
                x,
                y,
                STOOL_HALF,
                attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.6],
            ));
        }
        reg.reg(Level::Main, "window ledge", bx);
        let face = Compass::from_yaw(r[4]);
        let g = Group::of(FN).with("box", bx);
        reg.target(Level::Main, "window ledge", &[front_point(&bx, face, CLEAR_AISLE)], g);
    }
    // `if DINING_PLATFORM:` is a tuple's truthiness: a non-empty one always holds
    out.push(v.rect4(
        &*DINING_PLATFORM,
        attrs![fill = OAK, fill_opacity = "0.55", stroke = WALNUT, stroke_width = 1.2],
    ));
    reg.reg_kind(Level::Main, "floor-seating platform", *DINING_PLATFORM, Kind::Raised);
    let fh = FLOOR_CUSHION / 2;
    for &[cx, cy, seats, rot] in DINING_SOBANS.iter() {
        let rot = truthy(rot);
        let per = seats.floordiv(2);
        let length = SEAT_PITCH * per;
        let depth = if per == 3 { TABLE_DEPTH } else { TABLE_DEPTH_SMALL };
        let (w, h) = if rot { (depth, length) } else { (length, depth) };
        for [x, y] in soban_seats(cx, cy, seats, rot) {
            out.push(v.rect(
                x - fh,
                y - fh,
                x + fh,
                y + fh,
                attrs![fill = CUSHION, stroke = INK, stroke_width = 0.6],
            ));
        }
        out.push(v.rect(
            cx - w / 2,
            cy - h / 2,
            cx + w / 2,
            cy + h / 2,
            attrs![fill = WALNUT, stroke = INK, stroke_width = 0.8],
        ));
        let hood_r = if per == 3 { HOOD_R } else { HOOD_R_SMALL };
        out.push(v.circle(cx, cy, hood_r * GRILL_R, attrs![fill = EMBER]));
        out.push(v.circle(
            cx,
            cy,
            hood_r,
            attrs![fill = "none", stroke = BLACK, stroke_width = 1.2],
        ));
        let reach = depth / 2 + CHAIR_GAP + FLOOR_CUSHION;
        let bx = if rot {
            [cx - reach, cy - length / 2, cx + reach, cy + length / 2]
        } else {
            [cx - length / 2, cy - reach, cx + length / 2, cy + reach]
        };
        reg.reg(Level::Main, "soban + floor cushions", bx);
        for face in if rot {
            [Compass::E, Compass::W]
        } else {
            [Compass::N, Compass::S]
        } {
            let g = Group::of(FN).with("box", bx);
            reg.target(Level::Main, "floor cushions", &[front_point(&bx, face, CLEAR_AISLE)], g);
        }
    }
    for r in STATIONS.iter() {
        out.push(v.rect4(&r[..4], attrs![fill = WALNUT, stroke = INK, stroke_width = 1]));
        let rect = [r[0], r[1], r[2], r[3]];
        reg.reg(Level::Main, "service station", rect);
        let face = Compass::from_yaw(r[4]);
        reg.target(
            Level::Main,
            "service station",
            &[front_point(&rect, face, CLEAR_AISLE)],
            Group::of(FN),
        );
    }
    out
}
