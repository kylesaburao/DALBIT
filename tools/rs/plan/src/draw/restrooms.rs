//! The restroom pairs and the lift lobby's floor pieces, and the two plan functions the Python's 5c3 wrappers make of
//! them (render_plan.py:4104 to 4228): after each floor's own drawing, the wrapper registers and draws the restroom
//! block and the lobby pieces, so registration order, and so the TARGETS block, follows the wrappers.

use crate::consts::{
    AXIS_X, BRASS, CHANNEL_CUBES, CHANNELS, CLEAR_AISLE, CLEAR_PRIMARY, DARK_STONE, FIRE_DOOR_MAIN, INK, LIFT_DOOR,
    LIFT_SIZE, LIGHT, LOBBY, LOBBY_BENCH_D, LOBBY_CONSOLE_D, LOBBY_PLANTER, LOBBY_VITRINE_D, PAPER, PLANT, POCHE,
    RR_BASIN_PITCH, RR_BLOCK_LOWER, RR_BLOCK_MAIN, RR_DOOR, RR_STALL_D, RR_STALL_W, RR_STALLS_MAX, RR_VANITY_D,
    RR_WALL, WALNUT,
};
use crate::draw::furniture::lift_shafts;
use crate::draw::lower_floor::lower_plan as lower_plan_orig;
use crate::draw::main_floor::main_plan as main_plan_orig;
use crate::num::{Int, Num};
use crate::py;
use crate::registry::{Compass, Group, Kind, Level, Registry, front_point};
use crate::svg::View;
use crate::{attrs, text};

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "_rr_register";
/// A restroom's floor.
const ROOM_FLOOR: &str = "#e6e1d8";
/// A stall's fill.
const STALL: &str = "#d3cbbd";

/// A restroom: its name, interior rect and door (a0, a1) along y in the east wall.
pub type Room = (&'static str, [Num; 4], [Num; 2]);

/// A lobby floor piece: its name, rect and approach face (none for a piece with its own target).
pub type LobbyPiece = (&'static str, [Num; 4], Option<Compass>);

/// The block's rect on a level.
fn block(level: Level) -> [Num; 4] {
    if level == Level::Main {
        *RR_BLOCK_MAIN
    } else {
        *RR_BLOCK_LOWER
    }
}

/// render_plan.py:4104 `_rr_rooms`: the pair on a level. The block is split north-south into two rooms; each door is
/// on the block's east face at the shared wall's side, on whole studs.
#[must_use]
pub fn rr_rooms(level: Level) -> Vec<Room> {
    let [x0, y0, x1, y1] = block(level);
    let t = RR_WALL;
    let ym = (y0 + y1) / 2;
    let ix0 = x0 + if level == Level::Main { t } else { Int(0) }; // the lower block's west wall is the perimeter wall
    let s = [ix0, y0 + t, x1 - t, ym - t / 2];
    let n = [ix0, ym + t / 2, x1 - t, y1 - t];
    let (sa, na) = (py::floor(s[3] - RR_DOOR), py::ceil(n[1]));
    vec![
        ("restroom S", s, [sa, sa + RR_DOOR]),
        ("restroom N", n, [na, na + RR_DOOR]),
    ]
}

/// A restroom's fit: its stalls, vanity, aisle target and aisle width.
pub struct Fit {
    /// The stall rects.
    pub stalls: Vec<[Num; 4]>,
    /// The vanity rect.
    pub vanity: [Num; 4],
    /// The aisle target.
    pub aisle: [Num; 2],
    /// The aisle's width.
    pub aisle_width: Num,
}

/// render_plan.py:4116 `_rr_fit`: stalls along the west wall facing east, the aisle in front of them, the vanity on
/// the east wall beside the door with the backlit mirror over it.
#[must_use]
pub fn rr_fit(room: &[Num; 4], door: &[Num; 2]) -> Fit {
    let [x0, y0, x1, y1] = *room;
    let n = py::min(RR_STALLS_MAX, py::int((y1 - y0).floordiv(RR_STALL_W)));
    let sw = (y1 - y0) / n;
    let stalls = py::upto(n)
        .into_iter()
        .map(|i| [x0, y0 + i * sw, x0 + RR_STALL_D, y0 + (i + 1) * sw])
        .collect();
    let vanity = if door[0] - y0 > y1 - door[1] {
        // the door at the room's north end: the vanity south of it
        [x1 - RR_VANITY_D, y0, x1, door[0]]
    } else {
        [x1 - RR_VANITY_D, door[1], x1, y1]
    };
    let aisle = [x0 + RR_STALL_D + CLEAR_AISLE / 2, (y0 + y1) / 2];
    Fit {
        stalls,
        vanity,
        aisle,
        aisle_width: vanity[0] - (x0 + RR_STALL_D),
    }
}

/// render_plan.py:4131 `_lobby_pieces`: the lift lobby's floor pieces on a level.
#[must_use]
pub fn lobby_pieces(level: Level) -> Vec<LobbyPiece> {
    let [lx0, _ly0, lx1, ly1] = *LOBBY;
    let (west, _) = lift_shafts();
    let jamb = (LIFT_SIZE - LIFT_DOOR) / 2;
    let a0 = west[west.len() - 2][3] - jamb; // the bank's last pier (between its middle and north doors), clear of
    let a1 = west[west.len() - 1][1] + jamb; // the call panel on its first
    let (mid, bl) = ((a0 + a1) / 2, (a1 - a0) - 1); // half a stud of wall either side
    let mut out = vec![
        (
            "lobby bench",
            [lx0, mid - bl / 2, lx0 + LOBBY_BENCH_D, mid + bl / 2],
            Some(Compass::E),
        ),
        (
            "lobby bench",
            [lx1 - LOBBY_BENCH_D, mid - bl / 2, lx1, mid + bl / 2],
            Some(Compass::W),
        ),
    ];
    let fw = FIRE_DOOR_MAIN[1] - FIRE_DOOR_MAIN[0];
    let (c0, c1) = if level == Level::Main {
        (lx0 + 1, FIRE_DOOR_MAIN[0] - 1)
    } else {
        (*AXIS_X - fw / 2, *AXIS_X + fw / 2)
    };
    out.push(("lobby console", [c0, ly1 - LOBBY_CONSOLE_D, c1, ly1], Some(Compass::S)));
    let p = LOBBY_PLANTER;
    if level == Level::Main {
        // the vitrine in the north-east corner: on the east wall from the north door's pier (half a stud of wall
        // past its jamb, as the benches) to the back wall, at the far end from the call panels and off the axis
        out.push((
            "lobby vitrine",
            [
                lx1 - LOBBY_VITRINE_D,
                west[west.len() - 1][1] + jamb + LIFT_DOOR + 0.5,
                lx1,
                ly1,
            ],
            None,
        ));
    } else {
        out.push(("lobby planter", [lx1 - p, ly1 - p, lx1, ly1], None));
        out.push(("lobby planter", [lx0, ly1 - p, lx0 + p, ly1], None));
    }
    out
}

/// render_plan.py:4155 `_lobby_vitrine_spot`: where a shopper stands at the lobby vitrine (`r`): an aisle's half off
/// its open face and off the back wall.
#[must_use]
pub fn lobby_vitrine_spot(r: &[Num; 4]) -> [Num; 2] {
    [r[0] - CLEAR_AISLE / 2, LOBBY[3] - CLEAR_AISLE / 2]
}

/// render_plan.py:4160 `_rr_register`: registers a level's restroom block, stalls, vanities, the lobby pieces and
/// their walk targets.
pub fn rr_register(reg: &mut Registry, level: Level) {
    let [x0, y0, x1, y1] = block(level);
    let t = RR_WALL;
    let rooms = rr_rooms(level);
    let ym = (y0 + y1) / 2;
    if level == Level::Main {
        reg.reg_kind(level, "restroom wall", [x0, y0, x0 + t, y1], Kind::Solid);
    }
    for r in [
        [x0, y0, x1, y0 + t],
        [x0, ym - t / 2, x1, ym + t / 2],
        [x0, y1 - t, x1, y1],
    ] {
        reg.reg_kind(level, "restroom wall", r, Kind::Solid);
    }
    let doors: Vec<[Num; 2]> = rooms.iter().map(|(_, _, d)| *d).collect();
    reg.wall_with_openings(level, [x1 - t, y0, x1, y1], &doors, false);
    for (name, room, door) in &rooms {
        let fit = rr_fit(room, door);
        let (first, last) = (fit.stalls[0], fit.stalls[fit.stalls.len() - 1]);
        reg.reg(level, &format!("{name} stalls"), [first[0], first[1], last[2], last[3]]);
        reg.reg(level, &format!("{name} vanity"), fit.vanity);
        reg.target(level, &format!("{name} (aisle)"), &[fit.aisle], Group::of(FN));
        reg.target(
            level,
            &format!("{name} (vanity)"),
            &[front_point(&fit.vanity, Compass::W, CLEAR_AISLE)],
            Group::of(FN),
        );
    }
    if level == Level::Main {
        // the lane along the water stays a primary route beside the block
        reg.target_w(
            level,
            "lounge lane (restroom block)",
            &[[(x1 + CHANNEL_CUBES[0][0]) / 2, py::min(ym, CHANNELS[0][3])]],
            CLEAR_PRIMARY,
            Group::of(FN),
        );
    }
    for (name, r, f) in lobby_pieces(level) {
        reg.reg(level, name, r);
        if let Some(face) = f {
            let group = if name == "lobby bench" {
                Group::of(FN).with("r", r)
            } else {
                Group::of(FN)
            };
            reg.target(level, name, &[front_point(&r, face, CLEAR_AISLE)], group);
        }
        if name == "lobby vitrine" {
            reg.target(level, name, &[lobby_vitrine_spot(&r)], Group::of(FN));
        }
    }
}

/// render_plan.py:4187 `_rr_draw`: a level's restroom block and lobby pieces.
#[must_use]
pub fn rr_draw(v: &View, level: Level) -> Vec<String> {
    let mut out = Vec::new();
    let [x0, y0, x1, y1] = block(level);
    let lw = py::max(0.5, v.sc * 0.14);
    out.push(v.rect(x0, y0, x1, y1, attrs![fill = POCHE]));
    for (_name, room, door) in rr_rooms(level) {
        out.push(v.rect4(&room, attrs![fill = ROOM_FLOOR]));
        out.push(v.rect(
            x1 - RR_WALL - 0.2,
            door[0],
            x1 + 0.2,
            door[1],
            attrs![fill = ROOM_FLOOR],
        ));
        out.push(v.line(x1, door[0], x1, door[1], attrs![stroke = WALNUT, stroke_width = lw * 3]));
        let fit = rr_fit(&room, &door);
        for [sx0, sy0, sx1, sy1] in fit.stalls.iter().copied() {
            out.push(v.rect(
                sx0,
                sy0,
                sx1,
                sy1,
                attrs![fill = STALL, stroke = INK, stroke_width = 0.6],
            ));
            out.push(v.circle(
                (sx0 + sx1) / 2 - 0.6,
                (sy0 + sy1) / 2,
                0.9,
                attrs![fill = PAPER, stroke = INK, stroke_width = 0.5],
            ));
            out.push(v.line(
                sx1,
                (sy0 + sy1) / 2 - 1.5,
                sx1,
                (sy0 + sy1) / 2 + 1.5,
                attrs![stroke = WALNUT, stroke_width = lw * 3],
            ));
        }
        out.push(v.rect4(&fit.vanity, attrs![fill = DARK_STONE, stroke = INK, stroke_width = 0.6]));
        let [vx0, vy0, vx1, vy1] = fit.vanity;
        let nb = py::max(1, py::int((vy1 - vy0).floordiv(RR_BASIN_PITCH)));
        for i in py::upto(nb) {
            out.push(v.circle(
                (vx0 + vx1) / 2,
                vy0 + (i + 0.5) * (vy1 - vy0) / nb,
                0.6,
                attrs![fill = "#cfc8bc"],
            ));
        }
        out.push(v.line(vx1, vy0, vx1, vy1, attrs![stroke = LIGHT, stroke_width = lw * 4])); // the backlit mirror
        out.push(text!(
            v,
            fit.aisle[0] + 1,
            fit.aisle[1],
            "WC",
            size = py::max(6, v.sc * 1.6),
            fill = INK,
            weight = 700,
            halo = false
        ));
    }
    for (name, r, _face) in lobby_pieces(level) {
        let fill = match name {
            "lobby bench" => WALNUT,
            "lobby console" => DARK_STONE,
            "lobby planter" => PLANT,
            "lobby vitrine" => LIGHT,
            _ => panic!("KeyError: {name:?}"),
        };
        out.push(v.rect4(&r, attrs![fill = fill, stroke = BRASS, stroke_width = 0.5]));
    }
    out
}

/// render_plan.py:4218 `main_plan`: the main floor, then its restroom block and lobby pieces.
pub fn main_plan(reg: &mut Registry, v: &View) -> (Vec<String>, Num) {
    let (mut out, sec_y) = main_plan_orig(reg, v);
    rr_register(reg, Level::Main);
    out.extend(rr_draw(v, Level::Main));
    (out, sec_y)
}

/// render_plan.py:4224 `lower_plan`: the lower floor, then its restroom block and lobby pieces.
pub fn lower_plan(reg: &mut Registry, v: &View, sec_y: Num) -> Vec<String> {
    let mut out = lower_plan_orig(reg, v, sec_y);
    rr_register(reg, Level::Lower);
    out.extend(rr_draw(v, Level::Lower));
    out
}
