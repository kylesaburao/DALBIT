//! The building shell's drawing (render_plan.py:2145 to 2258): the core with its lifts, service lift and fire stair,
//! the façade's kinetic fins, and the monolithic U-stair round the light shaft.

use crate::consts::{
    BRASS, CLEAR_AISLE, CORE, CORE_DOOR, CORE_WALL, DARK_STONE, FAINT, FIN_ANGLE, FIN_DEPTH, FIN_STEP, FIRE_DOOR_LOWER,
    FIRE_DOOR_MAIN, FIRE_STAIR, FLIGHT_W, GLASS, INK, LANDING_N, LANDING_SLAB, LANDING_Y, LIFT_DOOR, LIFT_SIZE, LIGHT,
    LOBBY, LOBBY_WALL, POCHE, SHAFT, STAIR_TREAD, STONE, STONE_LO, SVC_DOOR_LOWER, SVC_DOOR_MAIN, SVC_LIFT, VOID,
    WORDMARK, Z_LANDING, Z_LOWER,
};
use crate::draw::furniture::lift_shafts;
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::fixed;
use crate::registry::Level;
use crate::svg::View;
use crate::{attrs, text};

/// The lifts' hatch and door colour.
const SHAFT_FILL: &str = "#cfc8bc";

/// render_plan.py:2145 `core`: the core's poché, lobby, lifts, service lift, fire stair and doors. `spawn` is the main
/// floor's lobby (dark stone, the spawn caption); `west` its service and fire doors on the west and south faces
/// (the lower floor's on the north).
#[must_use]
pub fn core(v: &View, spawn: bool, west: bool) -> Vec<String> {
    let [x0, y0, x1, y1] = CORE;
    let cx = (x0 + x1) / 2;
    let t = CORE_WALL;
    let mut out = vec![v.rect(x0, y0, x1, y1, attrs![fill = POCHE])];
    out.push(v.rect4(&*LOBBY, attrs![fill = if spawn { DARK_STONE } else { STONE_LO }]));
    let (lifts_w, lifts_e) = lift_shafts();
    let lw = py::max(0.5, v.sc * 0.14);
    for &[a, b, c, d] in lifts_w.iter().chain(&lifts_e) {
        out.push(v.rect(a, b, c, d, attrs![fill = SHAFT_FILL]));
        out.push(v.line(a, b, c, d, attrs![stroke = FAINT, stroke_width = lw]));
        out.push(v.line(a, d, c, b, attrs![stroke = FAINT, stroke_width = lw]));
    }
    let jamb = (LIFT_SIZE - LIFT_DOOR) / 2;
    for &[_, b, c, d] in &lifts_w {
        out.push(v.line(c, b + jamb, c, d - jamb, attrs![stroke = BRASS, stroke_width = lw * 3]));
    }
    for &[a, b, _, d] in &lifts_e {
        out.push(v.line(a, b + jamb, a, d - jamb, attrs![stroke = BRASS, stroke_width = lw * 3]));
    }
    // service lift (west, opens to the kitchen) and fire stair (east)
    let svc = *SVC_LIFT;
    out.push(v.rect4(&svc, attrs![fill = SHAFT_FILL]));
    out.push(v.line(
        svc[0],
        svc[1],
        svc[2],
        svc[3],
        attrs![stroke = FAINT, stroke_width = lw],
    ));
    out.push(v.line(
        svc[0],
        svc[3],
        svc[2],
        svc[1],
        attrs![stroke = FAINT, stroke_width = lw],
    ));
    if west {
        out.push(v.rect(
            x0 - 0.2,
            SVC_DOOR_MAIN[0],
            x0 + t + 0.2,
            SVC_DOOR_MAIN[1],
            attrs![fill = STONE],
        ));
    } else {
        out.push(v.rect(
            SVC_DOOR_LOWER[0],
            y1 - t - 0.2,
            SVC_DOOR_LOWER[1],
            y1 + 0.2,
            attrs![fill = STONE_LO],
        ));
    }
    let fs = *FIRE_STAIR;
    if west {
        out.push(v.rect(
            FIRE_DOOR_MAIN[0],
            LOBBY[3] - 0.2,
            FIRE_DOOR_MAIN[1],
            LOBBY[3] + LOBBY_WALL + 0.2,
            attrs![fill = DARK_STONE],
        ));
    } else {
        out.push(v.rect(
            FIRE_DOOR_LOWER[0],
            y1 - t - 0.2,
            FIRE_DOOR_LOWER[1],
            y1 + 0.2,
            attrs![fill = STONE_LO],
        ));
    }
    out.push(v.rect4(&fs, attrs![fill = "#d9d2c6"]));
    for xx in py::range(py::int(cx - 2), py::int(x1 - t), Int(2)) {
        out.push(v.line(xx, fs[1], xx, fs[3], attrs![stroke = FAINT, stroke_width = lw]));
    }
    // door to the hall, with the brass wordmark west of it (the host desk is east)
    out.push(v.rect(
        CORE_DOOR[0],
        y0 - 0.2,
        CORE_DOOR[1],
        y0 + t + 0.2,
        attrs![fill = if spawn { DARK_STONE } else { STONE_LO }],
    ));
    out.push(v.line4(
        &*WORDMARK,
        attrs![stroke = BRASS, stroke_width = py::max(1.2, v.sc * 0.4)],
    ));
    let fs_txt = py::max(7, v.sc * 1.9);
    if spawn {
        out.push(text!(
            v,
            cx,
            138,
            "SPAWN",
            size = fs_txt * 1.15,
            fill = "#efe6d4",
            weight = 700,
            halo = false
        ));
        out.push(text!(
            v,
            cx,
            133,
            "LIFT LOBBY",
            size = fs_txt * 0.9,
            fill = "#d7cbb3",
            halo = false
        ));
        out.push(text!(
            v,
            cx,
            128.5,
            "dark stone + brass",
            size = fs_txt * 0.8,
            fill = "#b9ad97",
            halo = false
        ));
    } else {
        out.push(text!(
            v,
            cx,
            135,
            "CORE",
            size = fs_txt,
            fill = INK,
            weight = 700,
            halo = false
        ));
    }
    out.push(text!(
        v,
        (svc[0] + svc[2]) / 2,
        156.5,
        "SVC",
        size = fs_txt * 0.8,
        fill = INK,
        weight = 700,
        halo = false
    ));
    out.push(text!(
        v,
        (fs[0] + fs[2]) / 2,
        156.5,
        "FIRE STAIR",
        size = fs_txt * 0.75,
        fill = INK,
        weight = 600,
        halo = false
    ));
    out
}

/// render_plan.py:2196 `facade_fins`: a glass line from (x0, y0) to (x1, y1) with kinetic fins on the outward side
/// (`normal`).
#[must_use]
pub fn facade_fins(v: &View, x0: Num, y0: Num, x1: Num, y1: Num, normal: (i64, i64)) -> Vec<String> {
    let lw = py::max(0.6, v.sc * 0.22);
    let mut out = vec![v.line(x0, y0, x1, y1, attrs![stroke = GLASS, stroke_width = lw * 1.6])];
    let length = py::hypot(x1 - x0, y1 - y0);
    let (ux, uy) = ((x1 - x0) / length, (y1 - y0) / length);
    let (nx, ny) = (Int(normal.0), Int(normal.1));
    let step = FIN_STEP;
    let n = py::int(Float(length).floordiv(step));
    let ang = py::radians(FIN_ANGLE);
    let fx = nx * py::cos(ang) - ny * py::sin(ang);
    let fy = nx * py::sin(ang) + ny * py::cos(ang);
    for i in py::upto(n + 1) {
        let (px, py_) = (x0 + ux * i * step, y0 + uy * i * step);
        out.push(v.line(
            px,
            py_,
            px + fx * FIN_DEPTH,
            py_ + fy * FIN_DEPTH,
            attrs![stroke = "#7d756b", stroke_width = lw * 1.3],
        ));
    }
    out
}

/// render_plan.py:2213 `stair_plan`: the monolithic U-stair round the light shaft, as seen on `level`.
#[must_use]
pub fn stair_plan(v: &View, level: Level) -> Vec<String> {
    let [vx0, vy0, vx1, vy1] = VOID;
    let [[w0, w1], [e0, e1]] = *FLIGHT_W;
    let lw = py::max(0.6, v.sc * 0.16);
    let mut out = Vec::new();
    let lower = level == Level::Lower;
    let dash = |a: Num, b: Num| format!("{} {}", fixed(a, 1), fixed(b, 1));
    if !lower {
        out.push(v.rect(vx0, vy0, vx1, vy1, attrs![fill = "#3a3632"])); // looking down into the void
    }
    out.push(v.rect4(&SHAFT, attrs![fill = LIGHT, filter = "url(#glow)", opacity = "0.9"]));
    out.push(v.rect4(
        &SHAFT,
        attrs![fill = "url(#shaft_v)", stroke = "#e0a948", stroke_width = lw],
    ));
    // landing at +10: overhead on the lower floor, walkable underneath
    let landings = [[vx0, vy0, vx1, LANDING_Y], [w1, LANDING_Y, e0, LANDING_N]];
    for r in landings {
        if lower {
            out.push(v.rect4(
                &r,
                attrs![
                    fill = "none",
                    stroke = POCHE,
                    stroke_width = lw,
                    stroke_dasharray = dash(v.sc * 1.5, v.sc)
                ],
            ));
        } else {
            out.push(v.rect4(&r, attrs![fill = "url(#conc_lt)", stroke = POCHE, stroke_width = lw]));
        }
    }
    // west flight (main -> landing), east flight (landing -> lower)
    for ((a, b), upper) in [((w0, w1), true), ((e0, e1), false)] {
        let solid = (level == Level::Main && upper) || (lower && !upper);
        let fill = if solid {
            "url(#conc_lt)"
        } else if lower {
            "none"
        } else {
            "#8b847a"
        };
        let flight_dash = if solid { String::new() } else { dash(v.sc * 1.5, v.sc) };
        out.push(v.rect(
            a,
            LANDING_Y,
            b,
            vy1,
            attrs![
                fill = fill,
                stroke = POCHE,
                stroke_width = lw * 1.5,
                stroke_dasharray = flight_dash
            ],
        ));
        for yy in py::range(LANDING_Y + *STAIR_TREAD, vy1, *STAIR_TREAD) {
            let tread_dash = if solid { String::new() } else { dash(v.sc, v.sc * 0.6) };
            out.push(v.line(
                a,
                yy,
                b,
                yy,
                attrs![
                    stroke = if solid { POCHE } else { "#5e5850" },
                    stroke_width = lw,
                    stroke_dasharray = tread_dash
                ],
            ));
        }
    }
    let arrow = |mid: Num| {
        format!(
            "<path d=\"M{},{} L{},{}\" stroke=\"{INK}\" stroke-width=\"{}\" marker-end=\"url(#arr)\"/>",
            fixed(v.x(mid), 1),
            fixed(v.y(vy1 - 2), 1),
            fixed(v.x(mid), 1),
            fixed(v.y(LANDING_Y + 2), 1),
            fixed(lw * 1.6, 2)
        )
    };
    if level == Level::Main {
        out.push(arrow((w0 + w1) / 2));
        out.push(text!(
            v,
            (w0 + w1) / 2,
            vy1 + 2.6,
            "DN",
            size = py::max(7, v.sc * 2),
            weight = 700
        ));
        // glass balustrade round the void except the top of the west flight
        for seg in [
            [w1, vy1, vx1, vy1],
            [vx1, vy1, vx1, vy0],
            [vx1, vy0, vx0, vy0],
            [vx0, vy0, vx0, vy1],
        ] {
            out.push(v.line4(&seg, attrs![stroke = GLASS, stroke_width = lw * 2.2]));
        }
    } else {
        out.push(arrow((e0 + e1) / 2));
        out.push(text!(
            v,
            (e0 + e1) / 2,
            vy1 + 2.6,
            "UP",
            size = py::max(7, v.sc * 2),
            weight = 700
        ));
        out.push(text!(
            v,
            (vx0 + vx1) / 2,
            vy0 - CLEAR_AISLE / 2, // in the walkway south of the landing: the tea alcove fills the floor under it
            &format!("walk under · headroom {}+", *Z_LANDING - Z_LOWER - LANDING_SLAB),
            size = py::max(6, v.sc * 1.6),
            weight = 700,
            fill = FAINT,
            spacing = 0.3
        ));
    }
    if !lower {
        out.push(v.rect(
            vx0,
            vy0,
            vx1,
            vy1,
            attrs![fill = "none", stroke = POCHE, stroke_width = lw * 3],
        ));
    }
    out
}
