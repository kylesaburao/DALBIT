//! The shared furniture and drawing pieces (render_plan.py:872 to 976): the grill table, the dining rafts, the
//! structural columns and the core's registration.

use crate::consts::{
    BLACK, BRASS, CHAIR_DEPTH, CHAIR_GAP, CHAIR_W, COL_R, COLS, CORE, CORE_DOOR, CORE_WALL, CROSS, CROSS_ARM,
    CROSS_SPAN, EMBER, GRILL_R, HOOD_R, HOOD_R_SMALL, INK, LIFT_PITCH, LIFT_SIZE, LIFTS_PER_BANK, LOBBY, LOBBY_WALL,
    OAK, OAK_LT, POCHE, SEAT_PITCH, STONE, TABLE_DEPTH, TABLE_DEPTH_SMALL, VENT_INSET, VENT_W, WALNUT, Z_RAFT,
    raft_cutouts,
};
use crate::num::Num;
use crate::py;
use crate::pyfmt::fixed;
use crate::registry::{Kind, Level, Registry, TableOpts};
use crate::svg::View;
use crate::{attrs, text};

/// render_plan.py:872 `grill_table`: a stone-top grill table, `seats / 2` chairs per long side; `rot` turns the long
/// axis north-south.
#[must_use]
pub fn grill_table(v: &View, cx: Num, cy: Num, k: TableOpts) -> Vec<String> {
    let TableOpts {
        rot,
        sides,
        hood,
        seats,
    } = k;
    let per = seats.floordiv(2);
    let length = SEAT_PITCH * per;
    let depth = if per == 3 { TABLE_DEPTH } else { TABLE_DEPTH_SMALL };
    let (w, h) = if rot { (depth, length) } else { (length, depth) };
    let offs: Vec<Num> = py::upto(per)
        .into_iter()
        .map(|i| (i - (per - 1) / 2) * SEAT_PITCH)
        .collect();
    let mut out = Vec::new();
    let lw = py::max(0.5, v.sc * 0.13);
    let (g0, g1, hw) = (CHAIR_GAP, CHAIR_GAP + CHAIR_DEPTH, CHAIR_W / 2);
    for d in offs {
        let chair = |x0: Num, y0: Num, x1: Num, y1: Num| {
            v.rect(x0, y0, x1, y1, attrs![fill = OAK_LT, stroke = INK, stroke_width = lw])
        };
        if rot {
            if sides.0 {
                out.push(chair(cx + w / 2 + g0, cy + d - hw, cx + w / 2 + g1, cy + d + hw));
            }
            if sides.1 {
                out.push(chair(cx - w / 2 - g1, cy + d - hw, cx - w / 2 - g0, cy + d + hw));
            }
        } else {
            if sides.0 {
                out.push(chair(cx + d - hw, cy + h / 2 + g0, cx + d + hw, cy + h / 2 + g1));
            }
            if sides.1 {
                out.push(chair(cx + d - hw, cy - h / 2 - g1, cx + d + hw, cy - h / 2 - g0));
            }
        }
    }
    out.push(v.rect(
        cx - w / 2,
        cy - h / 2,
        cx + w / 2,
        cy + h / 2,
        attrs![fill = "#3d3a37", stroke = INK, stroke_width = lw * 1.4],
    ));
    let hood_r = if per == 3 { HOOD_R } else { HOOD_R_SMALL };
    out.push(v.circle(cx, cy, hood_r * GRILL_R, attrs![fill = EMBER]));
    if hood == "ring" {
        out.push(v.circle(
            cx,
            cy,
            hood_r,
            attrs![fill = "none", stroke = BLACK, stroke_width = lw * 2.2],
        ));
        out.push(v.circle(
            cx,
            cy,
            hood_r,
            attrs![fill = "none", stroke = BRASS, stroke_width = lw * 0.8],
        ));
    } else if hood == "vent" {
        let half = length / 2 - VENT_INSET;
        if rot {
            out.push(v.rect(
                cx - VENT_W / 2,
                cy - half,
                cx + VENT_W / 2,
                cy + half,
                attrs![fill = BLACK],
            ));
        } else {
            out.push(v.rect(
                cx - half,
                cy - VENT_W / 2,
                cx + half,
                cy + VENT_W / 2,
                attrs![fill = BLACK],
            ));
        }
    }
    out
}

/// render_plan.py:923 `raft`: an oak raft's dashed outline, its column cut-outs and, with `label`, its caption.
#[must_use]
pub fn raft(v: &View, r: &[Num; 4], label: bool) -> Vec<String> {
    let [x0, y0, x1, y1] = *r;
    let lw = py::max(0.8, v.sc * 0.3);
    let mut out = vec![v.rect(
        x0,
        y0,
        x1,
        y1,
        attrs![
            fill = OAK,
            fill_opacity = "0.07",
            stroke = OAK,
            stroke_width = lw,
            stroke_dasharray = format!("{} {}", fixed(v.sc * 2.2, 1), fixed(v.sc * 1.2, 1))
        ],
    )];
    for c in raft_cutouts(r) {
        out.push(v.rect4(&c, attrs![fill = STONE, stroke = BRASS, stroke_width = lw]));
    }
    if label {
        out.push(text!(
            v,
            x0 + 1.5,
            y1 - 2.2,
            &format!("OAK RAFT +{}", *Z_RAFT),
            size = py::max(7, v.sc * 1.8),
            anchor = "start",
            fill = WALNUT,
            weight = 600,
            spacing = 0.8
        ));
    }
    out
}

/// render_plan.py:935 `cross_pts`: the centre column's cross outline, twelve points.
#[must_use]
pub fn cross_pts(cx: Num, cy: Num, a: Num, b: Num) -> Vec<[Num; 2]> {
    vec![
        [cx - a, cy + b],
        [cx + a, cy + b],
        [cx + a, cy + a],
        [cx + b, cy + a],
        [cx + b, cy - a],
        [cx + a, cy - a],
        [cx + a, cy - b],
        [cx - a, cy - b],
        [cx - a, cy - a],
        [cx - b, cy - a],
        [cx - b, cy + a],
        [cx - a, cy + a],
    ]
}

/// render_plan.py:941 `columns`: the centre column's cross and the ring columns, each with a dashed brass collar.
#[must_use]
pub fn columns(v: &View) -> Vec<String> {
    let fill = "url(#conc)";
    let (a, b) = (*CROSS_ARM / 2, CROSS_SPAN / 2);
    let dash = || format!("{} {}", fixed(v.sc * 1.5, 1), fixed(v.sc * 1.0, 1));
    let mut out = vec![
        v.poly(
            &cross_pts(CROSS[0], CROSS[1], a, b),
            attrs![fill = fill, stroke = POCHE, stroke_width = py::max(1.2, v.sc * 0.45)],
        ),
        v.poly(
            &cross_pts(CROSS[0], CROSS[1], a + 0.9, b + 0.9),
            attrs![
                fill = "none",
                stroke = BRASS,
                stroke_width = py::max(0.6, v.sc * 0.14),
                stroke_dasharray = dash()
            ],
        ),
    ];
    for &[x, y] in COLS.iter() {
        out.push(v.circle(
            x,
            y,
            COL_R,
            attrs![fill = fill, stroke = POCHE, stroke_width = py::max(1.2, v.sc * 0.45)],
        ));
        out.push(v.circle(
            x,
            y,
            COL_R + 0.9,
            attrs![
                fill = "none",
                stroke = BRASS,
                stroke_width = py::max(0.6, v.sc * 0.14),
                stroke_dasharray = dash()
            ],
        ));
    }
    out
}

/// render_plan.py:954 `reg_core`: the core as solid walls and shafts round its walkable lift lobby, entered through
/// the core door.
pub fn reg_core(reg: &mut Registry, level: Level) {
    let [x0, y0, x1, y1] = CORE;
    let [lx0, ly0, lx1, ly1] = *LOBBY;
    for r in [
        [x0, y0, lx0, y1],
        [lx1, y0, x1, y1],
        [lx0, ly1, lx1, y1],
        [lx0, y0, CORE_DOOR[0], ly0],
        [CORE_DOOR[1], y0, lx1, ly0],
    ] {
        reg.reg_kind(level, "core", r, Kind::Solid);
    }
}

/// render_plan.py:963 `lift_shafts`: the two banks of three lift shafts beside the lobby, (west bank, east bank) of
/// (x0, y0, x1, y1).
#[must_use]
pub fn lift_shafts() -> (Vec<[Num; 4]>, Vec<[Num; 4]>) {
    let rows: Vec<Num> = py::upto(LIFTS_PER_BANK)
        .into_iter()
        .map(|i| LOBBY[1] + i * LIFT_PITCH)
        .collect();
    (
        rows.iter()
            .map(|&y| [CORE[0] + CORE_WALL, y, LOBBY[0] - LOBBY_WALL, y + LIFT_SIZE])
            .collect(),
        rows.iter()
            .map(|&y| [LOBBY[2] + LOBBY_WALL, y, CORE[2] - CORE_WALL, y + LIFT_SIZE])
            .collect(),
    )
}
