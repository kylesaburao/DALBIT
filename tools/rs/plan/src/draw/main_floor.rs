//! The main floor plan as `main_plan` draws it before the restroom wrapper (render_plan.py:2498, the "01 main floor"
//! sheet): slab and floors, portal paving, rafts, water channels, stair, core, host desk, DJ booth, standing tables,
//! lounge, kitchen and dining; then [`super::main_portal`] (the portal, east wing and façades), the extras, the columns
//! and [`super::main_labels`] (labels, grid, dimension strings and section mark). Everything it draws it registers.

use crate::attrs;
use crate::consts::{
    AXIS_X, BLACK, BRASS, BUTCHER, CHANNELS, CLEAR_AISLE, CLEAR_PRIMARY, DARK_STONE, DINING_CORE, DINING_NORTH,
    DINING_NORTH_BANQUETTE, DINING_SOUTH, DJ_BRASS_Y, DJ_CONSOLE, DJ_FRONT, DJ_SPEAKERS, DJ_SPOT, EMBER, FAINT,
    FLIGHT_W, GLASS_IN, HOST_DESK, INK, INT_X, KITCHEN, KITCHEN_BACK, KITCHEN_DOOR, KITCHEN_ISLAND, KITCHEN_PASS,
    KITCHEN_RAFT, KITCHEN_SOUTH, KITCHEN_WEST, LOUNGE_PLINTH, LOUNGE_SOFA_HALF, LOUNGE_SOFA_X, LOUNGE_TABLE_HALF,
    LOUNGE_TABLE_X, LOUNGE_TREE, LOUNGE_Y, OAK, PAVING, PLATE, POCHE, PORTAL_X1, RAFTS, ROOM_WALL, STAND_REACH,
    STAND_TOP, STAND_X, STAND_Y, STONE, VOID, WATER, WATER_EDGE, channel_cubes,
};
use crate::draw::dining::dining_plan;
use crate::draw::extras::extras_main;
use crate::draw::furniture::{columns, raft, reg_core};
use crate::draw::main_labels::labels;
use crate::draw::main_portal::portal_and_facades;
use crate::draw::shell::{core, stair_plan};
use crate::num::Num;
use crate::py;
use crate::registry::{Group, Kind, Level, Registry};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "main_plan";
/// A sofa's cushion colour.
const SOFA: &str = "#efe7d8";
/// The planters' foliage line.
const FOLIAGE_LINE: &str = "#4f6b3b";
/// The foliage fill.
const FOLIAGE: &str = "#86a465";

/// render_plan.py:2498 `_main_plan_orig` (the original `main_plan`, which the 5c3 restroom wrapper calls): the main floor's elements and the
/// section line's y.
pub fn main_plan(reg: &mut Registry, v: &View) -> (Vec<String>, Num) {
    let mut out = Vec::new();
    let main = Level::Main;
    // slab + floors
    out.push(v.rect(
        0,
        0,
        PLATE,
        PLATE,
        attrs![fill = "#d9d1c4", stroke = POCHE, stroke_width = 2.5],
    ));
    out.push(v.rect(GLASS_IN, GLASS_IN, INT_X, PLATE - GLASS_IN, attrs![fill = STONE]));
    out.push(v.rect(
        PORTAL_X1,
        GLASS_IN,
        PLATE - GLASS_IN,
        PLATE - GLASS_IN,
        attrs![fill = STONE],
    ));
    // portal paving
    out.push(v.rect(INT_X, 0, PORTAL_X1, PLATE, attrs![fill = "#e0d8ca"]));
    for xx in py::range(INT_X + PAVING, PORTAL_X1, PAVING) {
        out.push(v.line(xx, 0, xx, PLATE, attrs![stroke = "#cbc2b3", stroke_width = 0.7]));
    }
    for yy in py::range(PAVING, PLATE, PAVING) {
        out.push(v.line(INT_X, yy, PORTAL_X1, yy, attrs![stroke = "#cbc2b3", stroke_width = 0.7]));
    }

    // rafts (drawn early so furniture sits on top; the kitchen's after the kitchen floor, which would hide it)
    for r in RAFTS {
        if r != KITCHEN_RAFT {
            out.extend(raft(v, &r, true));
        }
    }

    // water channels with stone cubes
    for ch in CHANNELS.iter() {
        out.push(v.rect4(ch, attrs![fill = WATER, stroke = WATER_EDGE, stroke_width = 1]));
        for cube in channel_cubes(ch) {
            out.push(v.rect4(&cube, attrs![fill = BLACK]));
        }
    }

    out.extend(stair_plan(v, main));
    out.extend(core(v, true, true));

    reg_core(reg, main);
    reg.reg_kind(main, "stair void", VOID, Kind::Solid);
    for ch in CHANNELS.iter() {
        // the water is walkable; only the stone cubes block
        for cube in channel_cubes(ch) {
            reg.reg_kind(main, "channel cube", cube, Kind::Solid);
        }
    }
    reg.target_w(
        main,
        "stair top",
        &[[(FLIGHT_W[0][0] + FLIGHT_W[0][1]) / 2, VOID[3] + CLEAR_PRIMARY / 2 + 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );

    // host desk against the core, east of the lift-lobby door
    let [hx0, hy0, hx1, hy1] = *HOST_DESK;
    out.push(v.rect(
        hx0,
        hy0,
        hx1,
        hy1,
        attrs![fill = DARK_STONE, stroke = INK, stroke_width = 1],
    ));
    out.push(v.line(hx0, hy0, hx1, hy0, attrs![stroke = BRASS, stroke_width = 1.6])); // brass front edge
    reg.reg(main, "host desk", *HOST_DESK);
    reg.target_w(
        main,
        "host desk",
        &[[(hx0 + hx1) / 2, hy0 - CLEAR_PRIMARY / 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );

    // DJ booth on the axis, back against the south façade, facing the hall
    out.push(v.rect4(&*DJ_CONSOLE, attrs![fill = POCHE, stroke = INK, stroke_width = 1]));
    out.push(v.line(
        DJ_CONSOLE[0],
        *DJ_BRASS_Y,
        DJ_CONSOLE[2],
        *DJ_BRASS_Y,
        attrs![stroke = BRASS, stroke_width = 1.6],
    ));
    out.push(v.circle(DJ_SPOT[0], DJ_SPOT[1], 1.3, attrs![fill = INK]));
    for r in *DJ_SPEAKERS {
        out.push(v.rect4(&r, attrs![fill = BLACK]));
    }
    reg.reg(
        main,
        "DJ booth",
        [DJ_SPEAKERS[0][0], DJ_SPEAKERS[0][1], DJ_SPEAKERS[1][2], *DJ_BRASS_Y],
    );
    reg.target_w(main, "DJ (front)", &[*DJ_FRONT], CLEAR_PRIMARY, Group::of(FN));

    // standing tables between the water channels, 2 x 2 about the axis; 12-wide lanes along both channels
    // and on the axis between the pairs
    let (top, reach) = (STAND_TOP / 2, STAND_TOP / 2 + STAND_REACH);
    for sx in *STAND_X {
        for sy in STAND_Y {
            out.push(v.rect(
                sx - reach,
                sy - reach,
                sx + reach,
                sy + reach,
                attrs![
                    fill = "none",
                    stroke = FAINT,
                    stroke_width = 0.8,
                    stroke_dasharray = "3 2"
                ],
            ));
            out.push(v.rect(
                sx - top,
                sy - top,
                sx + top,
                sy + top,
                attrs![fill = DARK_STONE, stroke = INK, stroke_width = 1],
            ));
            reg.reg(main, "standing table", [sx - reach, sy - reach, sx + reach, sy + reach]);
            let face = if sx < *AXIS_X {
                sx - reach - CLEAR_AISLE / 2
            } else {
                sx + reach + CLEAR_AISLE / 2
            };
            let group = Group::of(FN).with("sx", sx).with("sy", sy);
            reg.target(main, "standing table", &[[face, sy]], group);
        }
    }
    let lane_y = (STAND_Y[0] + STAND_Y[1]) / 2;
    let ([w0, e0], r0) = (*STAND_X, STAND_TOP / 2 + STAND_REACH);
    reg.target_w(
        main,
        "standing tables: west lane",
        &[[(CHANNELS[0][2] + w0 - r0) / 2, lane_y]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target_w(
        main,
        "standing tables: east lane",
        &[[(e0 + r0 + CHANNELS[1][0]) / 2, lane_y]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target_w(
        main,
        "standing tables: axis",
        &[[*AXIS_X, lane_y]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );

    // lounge (south-west of hall): sofas face each other across a table, long axis north-south,
    // leaving a 12-wide lane along the water channel
    let ([sw0, sw1], [se0, se1]) = (LOUNGE_SOFA_X[0], LOUNGE_SOFA_X[1]);
    for ty in LOUNGE_Y {
        let sofa = attrs![fill = SOFA, stroke = INK, stroke_width = 1];
        out.push(v.rect(sw0, ty - LOUNGE_SOFA_HALF, sw1, ty + LOUNGE_SOFA_HALF, sofa.clone()));
        out.push(v.rect(se0, ty - LOUNGE_SOFA_HALF, se1, ty + LOUNGE_SOFA_HALF, sofa));
        out.push(v.rect(
            LOUNGE_TABLE_X[0],
            ty - LOUNGE_TABLE_HALF,
            LOUNGE_TABLE_X[1],
            ty + LOUNGE_TABLE_HALF,
            attrs![fill = OAK, stroke = INK, stroke_width = 1],
        ));
        reg.reg(
            main,
            "lounge group",
            [sw0, ty - LOUNGE_SOFA_HALF, se1, ty + LOUNGE_SOFA_HALF],
        );
        reg.target(
            main,
            "lounge group",
            &[[Num::Float(23.5), ty]],
            Group::of(FN).with("ty", ty),
        );
    }
    // raw-stone tree plinth between the two groups
    let ([tx, ty], h) = (*LOUNGE_TREE, LOUNGE_PLINTH / 2);
    out.push(v.rect(
        tx - h,
        ty - h,
        tx + h,
        ty + h,
        attrs![fill = "url(#conc_lt)", stroke = INK, stroke_width = 1],
    ));
    out.push(v.circle(
        tx,
        ty,
        h * 0.75,
        attrs![fill = FOLIAGE, stroke = FOLIAGE_LINE, stroke_width = 0.8],
    ));
    out.push(v.circle(tx, ty, 0.5, attrs![fill = "#5a4a3a"]));
    reg.reg(main, "lounge tree plinth", [tx - h, ty - h, tx + h, ty + h]);

    // kitchen (west of core)
    let [kx0, ky0, kx1, ky1] = KITCHEN;
    out.push(v.rect(
        kx0,
        ky0,
        kx1,
        ky1,
        attrs![fill = "#e2e2df", stroke = INK, stroke_width = 1.2],
    ));
    out.push(v.rect4(
        &*KITCHEN_BACK,
        attrs![fill = "#9ea2a3", stroke = INK, stroke_width = 0.8],
    ));
    out.push(v.rect4(
        &*KITCHEN_WEST,
        attrs![fill = "#b9bcbd", stroke = INK, stroke_width = 0.8],
    ));
    out.push(v.rect4(
        &KITCHEN_ISLAND,
        attrs![fill = "#c9cccd", stroke = INK, stroke_width = 1],
    ));
    out.push(v.rect4(
        &*KITCHEN_PASS,
        attrs![fill = "#b9bcbd", stroke = INK, stroke_width = 0.8],
    ));
    out.push(v.rect4(&*BUTCHER, attrs![fill = "#f2d9c4", stroke = EMBER, stroke_width = 1]));
    for r in *KITCHEN_SOUTH {
        out.push(v.rect4(&r, attrs![fill = "#b9bcbd", stroke = INK, stroke_width = 0.8]));
    }
    out.push(v.rect(kx1 - ROOM_WALL, ky0, kx1, ky1, attrs![fill = POCHE])); // east wall
    out.push(v.rect(
        kx1 - 0.8,
        KITCHEN_DOOR[0],
        kx1 + 0.8,
        KITCHEN_DOOR[1],
        attrs![fill = STONE],
    )); // door to the service lift
    let mut pieces = vec![
        ("kitchen west counter", *KITCHEN_WEST),
        ("kitchen island", KITCHEN_ISLAND),
        ("kitchen pass", *KITCHEN_PASS),
        ("butcher display", *BUTCHER),
        ("kitchen back upstand", *KITCHEN_BACK),
    ];
    pieces.extend(KITCHEN_SOUTH.iter().map(|r| ("kitchen south counter", *r)));
    for (name, r) in pieces {
        reg.reg(main, name, r);
    }
    reg.wall_with_openings(main, [kx1 - ROOM_WALL, ky0, kx1, ky1], &[KITCHEN_DOOR], false);
    out.extend(raft(v, &KITCHEN_RAFT, false));
    reg.target(main, "butcher counter", &[[(kx0 + kx1) / 2, ky0 - 3]], Group::of(FN));
    reg.target(
        main,
        "butcher counter (east end)",
        &[[BUTCHER[2] - CLEAR_AISLE / 2, BUTCHER[1] - CLEAR_AISLE / 2]],
        Group::of(FN),
    );
    reg.target(main, "kitchen pass", &[[(kx0 + kx1) / 2, ky1 + 3]], Group::of(FN));
    // staff aisles inside the kitchen, reached from the service lift through the kitchen door
    let [ix0, iy0, ix1, iy1] = KITCHEN_ISLAND;
    let (kmid, imid) = ((kx0 + kx1) / 2, (iy0 + iy1) / 2);
    reg.target(
        main,
        "kitchen west aisle",
        &[[(KITCHEN_WEST[2] + ix0) / 2, imid]],
        Group::of(FN),
    );
    reg.target(
        main,
        "kitchen east aisle",
        &[[(ix1 + kx1 - ROOM_WALL) / 2, imid]],
        Group::of(FN),
    );
    reg.target(
        main,
        "kitchen behind the butcher display",
        &[[kmid, (BUTCHER[3] + iy0) / 2]],
        Group::of(FN),
    );
    reg.target(
        main,
        "kitchen behind the pass",
        &[[kmid, (iy1 + KITCHEN_PASS[1]) / 2]],
        Group::of(FN),
    );

    // dining: south (hall), core side, north, banquette row along the north glass
    out.extend(dining_plan(
        reg,
        v,
        &[
            ("south dining table", DINING_SOUTH.as_slice()),
            ("core-side table", DINING_CORE.as_slice()),
            ("north dining table", DINING_NORTH.as_slice()),
            ("banquette table", DINING_NORTH_BANQUETTE.as_slice()),
        ],
        true,
    ));

    portal_and_facades(reg, v, &mut out);
    out.extend(extras_main(reg, v));
    out.extend(columns(v));
    let sec_y = labels(v, &mut out);
    (out, sec_y)
}
