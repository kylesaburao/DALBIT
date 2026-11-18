//! The lower floor's HWA rooms and counters (render_plan.py:3169 to 3271): the private rooms (north row and west
//! rows), the floor-seating platform, the booked rooms' door plates, the communal grill counter and the glass-enclosed
//! bar. Drawn, registered and given walk targets.

use crate::attrs;
use crate::consts::{
    BACK_BAR, BAR_COUNTER, BAR_DOOR, BAR_GLASS, BAR_STOOL_SET, BAR_STOOLS, BRASS, CLEAR_AISLE, CLEAR_PRIMARY, COMMUNAL,
    COMMUNAL_STOOL_SET, COMMUNAL_STOOLS, EMBER, FLOOR_CUSHION, GLASS, GLASS_BAR_PICKUP, INK, LIGHT, LOWER_WALL,
    NORTH_DOOR_PLATES, NORTH_EXTRA_SCREEN_DOORS, NORTH_ROOM_EXTRA_TABLES, NORTH_ROOM_TABLE_Y, NORTH_ROOM_Y,
    NORTH_ROOMS, NORTH_SCREEN_DOORS, OAK, OAK_LT, PAPER, PLATE, POCHE, ROOM_OPEN_INSET, ROOM_WALL, STOOL_HALF,
    TRENCH_INSET, TRENCH_W, WALNUT, WEST_DOOR_PLATES, WEST_PLATFORM, WEST_PLATFORM_CUSHIONS, WEST_RESTROOM_ROOM,
    WEST_ROOM_TABLE_X, WEST_ROOM_TABLES, WEST_ROOM_X, WEST_ROOMS, WEST_SCREEN_DOORS, WEST_SOBAN,
};
use crate::num::{Int, Num};
use crate::py;
use crate::registry::{Group, Kind, Level, Registry, TableOpts};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "lower_plan";
/// A private room's floor.
const ROOM_FLOOR: &str = "#b9ad9b";

/// The private rooms: the north row (A3 and B3 stand as features in the wide end rooms) and the west rows.
fn private_rooms(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let (ny, wx, rw, ri) = (NORTH_ROOM_Y, WEST_ROOM_X, ROOM_WALL, ROOM_OPEN_INSET);
    let wi = LOWER_WALL[1];
    for (k, ([a, b, tx], door)) in py::enumerate(NORTH_ROOMS.iter().zip(NORTH_SCREEN_DOORS.iter())) {
        let extra: Vec<(Num, [Num; 2])> = NORTH_ROOM_EXTRA_TABLES
            .iter()
            .zip(NORTH_EXTRA_SCREEN_DOORS.iter())
            .filter(|([i, _], _)| *i == k)
            .map(|([_, x], dr)| (*x, *dr))
            .collect();
        let (a, b, tx) = (*a, *b, *tx);
        out.push(v.rect(
            a,
            ny,
            b,
            PLATE - wi,
            attrs![fill = ROOM_FLOOR, stroke = POCHE, stroke_width = 1.6],
        ));
        out.push(v.line(a + ri, ny, b - ri, ny, attrs![stroke = LIGHT, stroke_width = 3]));
        reg.reg_kind(lower, "north private room", [a, ny, b, PLATE - wi], Kind::Room);
        for r in [[a, ny, a + rw, PLATE - wi], [b - rw, ny, b, PLATE - wi]] {
            reg.reg_kind(lower, "room wall", r, Kind::Solid);
        }
        reg.wall_with_openings(lower, [a, ny, b, ny + rw], &[[a + ri, b - ri]], true);
        let mut doors = vec![*door];
        doors.extend(extra.iter().map(|(_, dr)| *dr));
        reg.wall_with_openings(lower, [a + ri, ny, b - ri, ny + rw], &doors, true); // screens
        for [d0, d1] in &doors {
            out.push(v.line(*d0, ny, *d1, ny, attrs![stroke = PAPER, stroke_width = 3.4]));
        }
        let mut xs = vec![tx];
        xs.extend(extra.iter().map(|(x, _)| *x));
        for x in xs {
            let k = TableOpts {
                seats: Int(4),
                ..TableOpts::default()
            };
            out.extend(reg.table(v, lower, "private-room table", x, NORTH_ROOM_TABLE_Y, k));
        }
    }
    for (k, (([b, d], [d0, d1]), ys)) in py::enumerate(
        WEST_ROOMS
            .iter()
            .zip(WEST_SCREEN_DOORS.iter())
            .zip(WEST_ROOM_TABLES.iter()),
    ) {
        let (b, d, d0, d1) = (*b, *d, *d0, *d1);
        out.push(v.rect(
            wi,
            b,
            wx,
            d,
            attrs![fill = ROOM_FLOOR, stroke = POCHE, stroke_width = 1.6],
        ));
        out.push(v.line(wx, b + ri, wx, d - ri, attrs![stroke = LIGHT, stroke_width = 3]));
        reg.reg_kind(lower, "west private room", [wi, b, wx, d], Kind::Room);
        for r in [[wi, b, wx, b + rw], [wi, d - rw, wx, d]] {
            reg.reg_kind(lower, "room wall", r, Kind::Solid);
        }
        reg.wall_with_openings(lower, [wx - rw, b, wx, d], &[[b + ri, d - ri]], false);
        if k != WEST_RESTROOM_ROOM {
            // the restroom room has no screen front: its front stays open
            reg.wall_with_openings(lower, [wx - rw, b + ri, wx, d - ri], &[[d0, d1]], false); // screens
            out.push(v.line(wx, d0, wx, d1, attrs![stroke = PAPER, stroke_width = 3.4]));
        }
        for &y in ys {
            let t = TableOpts {
                rot: true,
                seats: Int(4),
                ..TableOpts::default()
            };
            out.extend(reg.table(v, lower, "private-room table", WEST_ROOM_TABLE_X, y, t));
        }
    }
}

/// The floor-seating platform in place of one west room's second table: registered as "raised" (the column rule
/// applies; walking does not stop at one riser); the soban and its cushions block walking, and each cushion has its
/// own target behind it, as each seated side of a table has.
fn platform(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    out.push(v.rect4(
        &*WEST_PLATFORM,
        attrs![fill = OAK, fill_opacity = "0.55", stroke = WALNUT, stroke_width = 1.2],
    ));
    reg.reg_kind(lower, "floor-seating platform", *WEST_PLATFORM, Kind::Raised);
    let fh = FLOOR_CUSHION / 2;
    let sx = (WEST_SOBAN[0] + WEST_SOBAN[2]) / 2;
    for &[x, y] in WEST_PLATFORM_CUSHIONS.iter() {
        out.push(v.rect(
            x - fh,
            y - fh,
            x + fh,
            y + fh,
            attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.6],
        ));
        reg.target(
            lower,
            "floor-seating cushion",
            &[[x + py::copysign(fh + CLEAR_AISLE / 2, x - sx), y]],
            Group::of(FN),
        );
    }
    out.push(v.rect4(&*WEST_SOBAN, attrs![fill = WALNUT, stroke = INK, stroke_width = 0.8]));
    let xs: Vec<Num> = WEST_PLATFORM_CUSHIONS.iter().map(|c| c[0]).collect();
    let lo = py::min_from(xs[0], xs[1..].iter().copied());
    let hi = py::max_from(xs[0], xs[1..].iter().copied());
    reg.reg(
        lower,
        "soban + floor cushions",
        [lo - fh, WEST_SOBAN[1], hi + fh, WEST_SOBAN[3]],
    );
    // the booked rooms' brass door plates (brief 29 item 3) on the fronts' corridor faces beside their walk-in gaps,
    // reserved solid as if proud of the wall line
    for plates in NORTH_DOOR_PLATES.iter().chain(WEST_DOOR_PLATES.iter()) {
        for &[x0, y0, x1, y1, _] in plates {
            out.push(v.rect(x0, y0, x1, y1, attrs![fill = BRASS, stroke = BRASS, stroke_width = 2.4]));
            reg.reg_kind(lower, "door plate", [x0, y0, x1, y1], Kind::Solid);
        }
    }
}

/// The communal grill counter (north of the core).
fn communal(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let [cx0, cy0, cx1, cy1] = *COMMUNAL;
    let cs = COMMUNAL_STOOL_SET;
    out.push(v.rect4(&*COMMUNAL, attrs![fill = "#2f2c2a", stroke = INK, stroke_width = 1.2]));
    let (tm, tw) = ((cy0 + cy1) / 2, TRENCH_W / 2); // one ember trench under a brass-edged grate, downdraft only
    out.push(v.rect(
        cx0 + TRENCH_INSET,
        tm - tw,
        cx1 - TRENCH_INSET,
        tm + tw,
        attrs![fill = EMBER, stroke = BRASS, stroke_width = 1.2],
    ));
    for dy in [-tw / 2, Int(0), tw / 2] {
        out.push(v.line(
            cx0 + TRENCH_INSET,
            tm + dy,
            cx1 - TRENCH_INSET,
            tm + dy,
            attrs![stroke = "#3a3632", stroke_width = 0.5],
        ));
    }
    for &x in COMMUNAL_STOOLS.iter() {
        for sy in [cy0 - cs, cy1 + cs] {
            out.push(v.rect(
                x - STOOL_HALF,
                sy - STOOL_HALF,
                x + STOOL_HALF,
                sy + STOOL_HALF,
                attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.6],
            ));
        }
    }
    reg.reg(
        lower,
        "communal counter + stools",
        [cx0, cy0 - cs - STOOL_HALF, cx1, cy1 + cs + STOOL_HALF],
    );
    reg.target_w(
        lower,
        "communal counter (south side)",
        &[[Int(84), Int(170)]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target(
        lower,
        "communal counter (north side)",
        &[[Int(84), Int(197)]],
        Group::of(FN),
    );
    reg.target_w(
        lower,
        "north private rooms (front)",
        &[[Int(74), Int(198)]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
}

/// The glass-enclosed bar at the stair foot, backlit back-bar along the south wall.
fn glass_bar(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let lower = Level::Lower;
    let [gx0, gy0, gx1, gy1] = *BAR_GLASS;
    let [bx0, by0, bx1, by1] = *BAR_COUNTER;
    let bar_stool_y = by1 + BAR_STOOL_SET;
    out.push(v.rect4(&*BAR_COUNTER, attrs![fill = WALNUT, stroke = INK, stroke_width = 1.2]));
    out.push(v.line(
        bx0,
        by1 + 0.4,
        bx1,
        by1 + 0.4,
        attrs![stroke = BRASS, stroke_width = 1.6],
    ));
    out.push(v.rect4(&*BACK_BAR, attrs![fill = LIGHT, opacity = "0.9"]));
    out.push(v.rect4(&*BACK_BAR, attrs![fill = LIGHT, filter = "url(#glow)", opacity = "0.6"]));
    for &x in BAR_STOOLS.iter() {
        out.push(v.rect(
            x - STOOL_HALF,
            bar_stool_y - STOOL_HALF,
            x + STOOL_HALF,
            bar_stool_y + STOOL_HALF,
            attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.6],
        ));
    }
    reg.reg(lower, "bar counter + stools", [bx0, by0, bx1, bar_stool_y + STOOL_HALF]);
    reg.reg(lower, "back-bar", *BACK_BAR);
    reg.target(
        lower,
        "glass bar (behind the counter)",
        &[[(bx0 + bx1) / 2, (BACK_BAR[3] + by0) / 2]],
        Group::of(FN),
    );
    reg.target(lower, "glass bar pickup", &[*GLASS_BAR_PICKUP], Group::of(FN));
    let [d0, d1] = *BAR_DOOR;
    out.push(v.rect(gx0, gy0, gx1, gy1, attrs![fill = GLASS, opacity = "0.08"]));
    for seg in [
        [gx0, gy0, gx0, gy1],
        [gx1, gy0, gx1, gy1],
        [gx0, gy1, d0, gy1],
        [d1, gy1, gx1, gy1],
    ] {
        out.push(v.line4(&seg, attrs![stroke = GLASS, stroke_width = 2.6]));
    }
    for x in py::range(gx0 + 6, gx1, Int(6)) {
        if !(d0 <= x && x <= d1) {
            out.push(v.line(x, gy1 - 0.8, x, gy1 + 0.8, attrs![stroke = GLASS, stroke_width = 1.4]));
        }
    }
    for y in py::range(gy0 + 6, gy1, Int(6)) {
        for x in [gx0, gx1] {
            out.push(v.line(x - 0.8, y, x + 0.8, y, attrs![stroke = GLASS, stroke_width = 1.4]));
        }
    }
    for (a, b) in [(d0, (d0 + d1) / 2), (d1, (d0 + d1) / 2)] {
        out.push(v.line(
            a,
            gy1,
            a + (b - a) * 0.7,
            gy1 + 4,
            attrs![stroke = GLASS, stroke_width = 1.2],
        ));
    }
    out.push(v.line(
        d0,
        gy1,
        d1,
        gy1,
        attrs![stroke = GLASS, stroke_width = 0.8, stroke_dasharray = "3 3"],
    ));
    reg.reg_kind(lower, "glass bar enclosure", [gx0, gy0, gx1, gy1], Kind::Room);
    for r in [[gx0, gy0, gx0 + 0.8, gy1], [gx1 - 0.8, gy0, gx1, gy1]] {
        reg.reg_kind(lower, "bar glass", r, Kind::Solid);
    }
    reg.wall_with_openings(lower, [gx0, gy1 - 0.8, gx1, gy1], &[[d0, d1]], true);
    reg.target_w(
        lower,
        "glass bar door (outside)",
        &[[py::sum(*BAR_DOOR) / 2, gy1 + 6]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target(
        lower,
        "glass bar (inside, at the stools)",
        &[[py::sum(*BAR_DOOR) / 2, gy1 - 6]],
        Group::of(FN),
    );
}

/// The private rooms, platform and plates, the communal counter and the glass bar, in the Python's order.
pub fn rooms_and_counters(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    private_rooms(reg, v, out);
    platform(reg, v, out);
    communal(reg, v, out);
    glass_bar(reg, v, out);
}
