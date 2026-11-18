//! The main floor's 5c3 extras (render_plan.py:476 to 572): the meat fridge, waiting lounge, coffee bar, wine wall,
//! hall planters, vase plinths, channel lanterns, patio heaters, lawn game table, lean rails, telescopes, drinks cart
//! and the portal planters' pines and herb bay: drawn, registered and given walk targets.

use crate::consts::{
    BLACK, BRASS, CART_COUNTER, CART_RECT, CART_STOOL_X, CART_STRIP, CART_Y, CHANNEL_LANTERNS, CLEAR_AISLE, COFFEE_BAR,
    CORE, EMBER, GAME_CUSHION, GAME_REACH, GAME_TABLE, GAME_TABLE_S, HALL_PLANTERS, HEATERS, HERB_BAY, INK, LEAN_RAILS,
    LIGHT, MEAT_FRIDGE, OAK, PAPER, PEDESTAL_W, PINE_BAYS, PLANTER_BAYS, PLATE, STONE_LO, STOOL_HALF, STOOL_PITCH,
    TELESCOPES, VASE_PLINTHS, WAIT_GAP, WAIT_LOUNGE, WAIT_SOFA_D, WAIT_TABLE_D, WALNUT, WINE_WALL, pitch_row,
};
use crate::num::Int;
use crate::py;
use crate::registry::{Compass, Group, Kind, Level, Registry, front_point};
use crate::svg::View;
use crate::{attrs, text};

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "extras_main";
/// A sofa's cushion colour.
const SOFA: &str = "#efe7d8";

/// render_plan.py:476 `extras_main`: the 5c3 extras on the main floor and the portal: drawn, registered and given
/// walk targets.
pub fn extras_main(reg: &mut Registry, v: &View) -> Vec<String> {
    let mut out = Vec::new();
    let mut r = *MEAT_FRIDGE;
    out.push(v.rect4(&r, attrs![fill = "#f2d9c4", stroke = EMBER, stroke_width = 1]));
    reg.reg(Level::Main, "meat display fridge", r);
    out.push(text!(
        v,
        (r[0] + r[2]) / 2,
        r[1] - 2.2,
        "MEAT",
        size = 7,
        weight = 700,
        fill = "#9a4f25",
        spacing = 1
    ));
    let [x0, y0, x1, y1] = *WAIT_LOUNGE;
    let west = x1 == CORE[0]; // option C stands against the core's west face, facing west
    let pt = if west {
        out.push(v.rect(
            x1 - *WAIT_SOFA_D,
            y0 + *WAIT_SOFA_D + *WAIT_GAP,
            x1,
            y1 - *WAIT_SOFA_D - *WAIT_GAP,
            attrs![fill = SOFA, stroke = INK, stroke_width = 1],
        ));
        out.push(v.rect(
            x0,
            y0 + *WAIT_SOFA_D + *WAIT_GAP,
            x0 + *WAIT_TABLE_D,
            y1 - *WAIT_SOFA_D - *WAIT_GAP,
            attrs![fill = OAK, stroke = INK, stroke_width = 1],
        ));
        for (a, b) in [(y0, y0 + *WAIT_SOFA_D), (y1 - *WAIT_SOFA_D, y1)] {
            out.push(v.rect(
                x0,
                a,
                x0 + *WAIT_SOFA_D,
                b,
                attrs![fill = SOFA, stroke = INK, stroke_width = 1],
            ));
        }
        [x0 - CLEAR_AISLE / 2, (y0 + y1) / 2]
    } else {
        out.push(v.rect(
            x0 + *WAIT_SOFA_D + *WAIT_GAP,
            y1 - *WAIT_SOFA_D,
            x1 - *WAIT_SOFA_D - *WAIT_GAP,
            y1,
            attrs![fill = SOFA, stroke = INK, stroke_width = 1],
        ));
        out.push(v.rect(
            x0 + *WAIT_SOFA_D + *WAIT_GAP,
            y0,
            x1 - *WAIT_SOFA_D - *WAIT_GAP,
            y0 + *WAIT_TABLE_D,
            attrs![fill = OAK, stroke = INK, stroke_width = 1],
        ));
        for (a, b) in [(x0, x0 + *WAIT_SOFA_D), (x1 - *WAIT_SOFA_D, x1)] {
            out.push(v.rect(
                a,
                y0,
                b,
                y0 + *WAIT_SOFA_D,
                attrs![fill = SOFA, stroke = INK, stroke_width = 1],
            ));
        }
        [(x0 + x1) / 2, y0 - CLEAR_AISLE / 2]
    };
    reg.reg(Level::Main, "waiting lounge", [x0, y0, x1, y1]);
    reg.target(Level::Main, "waiting lounge", &[pt], Group::of(FN));
    r = *COFFEE_BAR;
    out.push(v.rect4(&r, attrs![fill = OAK, stroke = INK, stroke_width = 1]));
    out.push(if r[2] == CORE[0] {
        v.line(r[0], r[1], r[0], r[3], attrs![stroke = BRASS, stroke_width = 1.4])
    } else {
        v.line(r[0], r[1], r[2], r[1], attrs![stroke = BRASS, stroke_width = 1.4])
    });
    reg.reg(Level::Main, "coffee bar", r);
    let face_w = r[2] == CORE[0];
    let face = if face_w { Compass::W } else { Compass::S };
    reg.target(
        Level::Main,
        "coffee bar",
        &[front_point(&r, face, CLEAR_AISLE)],
        Group::of(FN),
    );
    out.push(text!(
        v,
        if face_w { r[0] - 3.2 } else { (r[0] + r[2]) / 2 },
        if face_w { (r[1] + r[3]) / 2 } else { r[1] - 2.2 },
        "COFFEE",
        size = 7,
        weight = 700,
        spacing = 1,
        rotate = if face_w { Int(-90) } else { Int(0) }
    ));
    r = *WINE_WALL;
    out.push(v.rect4(&r, attrs![fill = "#c9d9de", stroke = WALNUT, stroke_width = 1.2]));
    for yy in py::range(py::int(r[1]) + 2, py::int(r[3]), Int(2)) {
        out.push(v.line(r[0], yy, r[2], yy, attrs![stroke = WALNUT, stroke_width = 0.6]));
    }
    reg.reg(Level::Main, "wine wall", r);
    reg.target(
        Level::Main,
        "wine wall",
        &[front_point(&r, Compass::E, CLEAR_AISLE)],
        Group::of(FN),
    );
    out.push(text!(
        v,
        r[2] + 2.4,
        (r[1] + r[3]) / 2,
        "WINE WALL",
        size = 7,
        weight = 700,
        fill = WALNUT,
        spacing = 1,
        rotate = -90
    ));
    for r in HALL_PLANTERS.iter() {
        out.push(v.rect4(r, attrs![fill = "url(#conc_lt)", stroke = INK, stroke_width = 1]));
        out.push(v.circle(
            (r[0] + r[2]) / 2,
            (r[1] + r[3]) / 2,
            0.9,
            attrs![fill = "#86a465", stroke = "#4f6b3b", stroke_width = 0.8],
        ));
        reg.reg(Level::Main, "hall planter", *r);
    }
    for r in VASE_PLINTHS.iter() {
        out.push(v.rect4(r, attrs![fill = STONE_LO, stroke = INK, stroke_width = 0.8]));
        out.push(v.circle((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, 0.6, attrs![fill = "#9fb8a0"]));
        reg.reg(Level::Main, "vase plinth", *r);
    }
    for r in CHANNEL_LANTERNS.iter() {
        out.push(v.rect4(r, attrs![fill = STONE_LO, stroke = BLACK, stroke_width = 0.8]));
        reg.reg_kind(Level::Main, "channel lantern", *r, Kind::Solid);
    }
    let h = PEDESTAL_W / 2;
    for &[x, y] in HEATERS.iter() {
        out.push(v.rect(x - h, y - h, x + h, y + h, attrs![fill = BLACK]));
        out.push(v.circle(x, y, h * 1.6, attrs![fill = "none", stroke = EMBER, stroke_width = 0.8]));
        reg.reg(Level::Main, "patio heater", [x - h, y - h, x + h, y + h]);
    }
    let [gx, gy] = *GAME_TABLE;
    let (g, t) = (*GAME_REACH, GAME_TABLE_S / 2);
    for (dx, dy) in [(0i64, 1i64), (0, -1), (1, 0), (-1, 0)] {
        let (cx_, cy_) = (gx + dx * (g - GAME_CUSHION / 2), gy + dy * (g - GAME_CUSHION / 2));
        out.push(v.rect(
            cx_ - GAME_CUSHION / 2,
            cy_ - GAME_CUSHION / 2,
            cx_ + GAME_CUSHION / 2,
            cy_ + GAME_CUSHION / 2,
            attrs![fill = SOFA, stroke = INK, stroke_width = 0.8],
        ));
    }
    out.push(v.rect(
        gx - t,
        gy - t,
        gx + t,
        gy + t,
        attrs![fill = OAK, stroke = INK, stroke_width = 1],
    ));
    reg.reg(Level::Main, "lawn game table", [gx - g, gy - g, gx + g, gy + g]);
    for pt in [
        [gx, gy + g + CLEAR_AISLE / 2],
        [gx, gy - g - CLEAR_AISLE / 2],
        [gx - g - CLEAR_AISLE / 2, gy],
    ] {
        let group = Group::of(FN).with("gx", gx).with("gy", gy);
        reg.target(Level::Main, "lawn game table", &[pt], group);
    }
    for r in LEAN_RAILS.iter() {
        out.push(v.rect4(r, attrs![fill = OAK, stroke = INK, stroke_width = 0.6]));
        reg.reg(Level::Main, "lean rail", *r);
    }
    for &[x, y] in TELESCOPES.iter() {
        out.push(v.rect(
            x - h,
            y - h,
            x + h,
            y + h,
            attrs![fill = BRASS, stroke = INK, stroke_width = 0.8],
        ));
        reg.reg(Level::Main, "telescope", [x - h, y - h, x + h, y + h]);
        let side = if y < PLATE / 2 { Int(1) } else { Int(-1) };
        reg.target(
            Level::Main,
            "telescope",
            &[[x, y + (h + CLEAR_AISLE / 2) * side]],
            Group::of(FN),
        );
    }
    let (cs, cc) = (*CART_STRIP, *CART_COUNTER);
    out.push(v.rect4(
        &cs,
        attrs![fill = LIGHT, opacity = "0.45", stroke = INK, stroke_width = 0.6],
    ));
    out.push(v.rect4(&cc, attrs![fill = WALNUT, stroke = INK, stroke_width = 1]));
    out.push(v.line(
        cc[0] + 0.4,
        cc[1],
        cc[0] + 0.4,
        cc[3],
        attrs![stroke = "#f4f6f8", stroke_width = 1.2],
    ));
    for y in pitch_row(CART_Y[0], CART_Y[1], STOOL_PITCH) {
        out.push(v.rect(
            *CART_STOOL_X - STOOL_HALF,
            y - STOOL_HALF,
            *CART_STOOL_X + STOOL_HALF,
            y + STOOL_HALF,
            attrs![fill = "#8a7560", stroke = INK, stroke_width = 0.6],
        ));
    }
    reg.reg(Level::Main, "drinks cart", *CART_RECT);
    reg.target(
        Level::Main,
        "drinks cart",
        &[front_point(&CART_RECT, Compass::W, CLEAR_AISLE)],
        Group::of(FN),
    );
    out.push(text!(
        v,
        (cc[0] + cc[2]) / 2,
        (CART_Y[0] + CART_Y[1]) / 2,
        "drinks cart",
        size = 7,
        weight = 700,
        fill = PAPER,
        spacing = 0.5,
        rotate = -90,
        halo = false
    ));
    for &i in PINE_BAYS.iter() {
        let b = py::item(&PLANTER_BAYS, i);
        out.push(v.circle((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, 1.2, attrs![fill = "#3f5a33"]));
    }
    let b = py::item(&PLANTER_BAYS, *HERB_BAY);
    out.push(v.rect(
        b[0] + 1,
        b[1] + 1,
        b[2] - 1,
        b[3] - 1,
        attrs![
            fill = "none",
            stroke = OAK,
            stroke_width = 1.2,
            stroke_dasharray = "2 1.5"
        ],
    ));
    out
}
