//! The main floor's portal and façades (render_plan.py:2620 to 2692, inside `main_plan`): the terrace grills, lawn,
//! cabanas, planters, loungers, benches and garden targets, the east wing's tables, the façade glass with its fins and
//! sliding panels, and the portal ends' balustrades. Drawn, registered and given walk targets.

use crate::attrs;
use crate::consts::{
    BALUSTRADE_INSET, BENCH_ROWS, BENCH_X, BRASS, CABANA, CABANA_X, CABANA_Y, CLEAR_AISLE, CLEAR_PRIMARY, DINING_WING,
    GLASS, GLASS_IN, INK, INT_X, LAWN_RECT, LOUNGER_HALF, LOUNGER_ROWS, LOUNGER_TABLE_HALF, LOUNGER_TABLE_X, LOUNGER_X,
    OAK, OAK_LT, PANEL_OFFSET, PLANT, PLANTER_BAYS, PLATE, PORTAL_DOOR, PORTAL_X1, TERRACE_X, TERRACE_Y, WING_DOOR,
};
use crate::draw::dining::dining_plan;
use crate::draw::shell::facade_fins;
use crate::num::{Int, Num};
use crate::py;
use crate::registry::{Group, Kind, Level, Registry, TableOpts};
use crate::svg::View;

/// The function the grouping data names as the caller of this module's targets.
const FN: &str = "main_plan";
/// The planters' foliage line.
const FOLIAGE_LINE: &str = "#4f6b3b";
/// The foliage fill.
const FOLIAGE: &str = "#86a465";

/// The portal (terrace grills 12 off the glass, lawn, cabanas, planters, loungers; the row and the planters break on
/// the line of the two sliding openings), the east wing's tables and the façades.
pub fn portal_and_facades(reg: &mut Registry, v: &View, out: &mut Vec<String>) {
    let main = Level::Main;
    // portal: terrace grills (12 off the glass), lawn, cabanas, planters, loungers; the row and the
    // planters break on the line of the two sliding openings
    out.push(v.rect4(
        &LAWN_RECT,
        attrs![fill = "url(#lawn)", stroke = PLANT, stroke_width = 1],
    ));
    let ch = CABANA / 2;
    for cy in CABANA_Y {
        out.push(v.rect(
            *CABANA_X - ch,
            cy - ch,
            *CABANA_X + ch,
            cy + ch,
            attrs![fill = "#f6f1e6", fill_opacity = "0.75", stroke = OAK, stroke_width = 2],
        ));
        out.push(v.rect(
            *CABANA_X - 4.8,
            cy - 4.8,
            *CABANA_X + 4.8,
            cy + 4.8,
            attrs![
                fill = "none",
                stroke = "#d8cfbf",
                stroke_width = 1,
                stroke_dasharray = "4 3"
            ],
        ));
        out.push(v.circle(*CABANA_X, cy, 0.9, attrs![fill = BRASS]));
        reg.reg_kind(
            main,
            "cabana",
            [*CABANA_X - ch, cy - ch, *CABANA_X + ch, cy + ch],
            Kind::Solid,
        );
        reg.target(
            main,
            "cabana",
            &[[*CABANA_X, cy - 9], [*CABANA_X, cy + 9]],
            Group::of(FN).with("cy", cy),
        );
    }
    for cy in TERRACE_Y {
        let k = TableOpts {
            rot: true,
            hood: "vent",
            ..TableOpts::default()
        };
        out.extend(reg.table(v, main, "terrace grill", TERRACE_X, cy, k));
    }
    for [px0, a, px1, b] in PLANTER_BAYS.iter().copied() {
        out.push(v.rect(
            px0,
            a,
            px1,
            b,
            attrs![fill = PLANT, stroke = FOLIAGE_LINE, stroke_width = 1],
        ));
        out.push(v.circle(
            (px0 + px1) / 2,
            (a + b) / 2,
            2.8,
            attrs![fill = FOLIAGE, stroke = FOLIAGE_LINE, stroke_width = 0.8],
        ));
        reg.reg_kind(main, "planter", [px0, a, px1, b], Kind::Solid);
    }
    for cx in LOUNGER_X {
        for [a, b] in LOUNGER_ROWS {
            out.push(v.rect(
                cx - LOUNGER_HALF,
                a,
                cx + LOUNGER_HALF,
                b,
                attrs![fill = OAK_LT, stroke = INK, stroke_width = 0.8],
            ));
        }
    }
    for [a, b] in LOUNGER_ROWS {
        reg.reg(
            main,
            "loungers",
            [
                LOUNGER_X[0] - LOUNGER_HALF,
                a,
                LOUNGER_X[LOUNGER_X.len() - 1] + LOUNGER_HALF,
                b,
            ],
        );
    }
    let th = LOUNGER_TABLE_HALF;
    for [a, b] in LOUNGER_ROWS {
        let ty = (a + b) / 2;
        // approached from the garden side of its row (the row's edge toward the plate's middle)
        let edge = if ty < PLATE / 2 {
            b + CLEAR_AISLE / 2
        } else {
            a - CLEAR_AISLE / 2
        };
        for tx in LOUNGER_TABLE_X.iter().copied() {
            out.push(v.rect(
                tx - th,
                ty - th,
                tx + th,
                ty + th,
                attrs![fill = OAK, stroke = INK, stroke_width = 0.8],
            ));
            reg.reg(main, "lounger side table", [tx - th, ty - th, tx + th, ty + th]);
            reg.target(main, "lounger side table", &[[tx, edge]], Group::of(FN));
        }
    }
    for [a, b] in BENCH_ROWS {
        out.push(v.rect(
            BENCH_X[0],
            a,
            BENCH_X[1],
            b,
            attrs![fill = "#cfc6b6", stroke = INK, stroke_width = 0.8],
        ));
    }
    for [a, b] in BENCH_ROWS {
        reg.reg(main, "bench", [BENCH_X[0], a, BENCH_X[1], b]);
    }
    reg.target(main, "garden lounge (south)", &[[Int(165), Int(22)]], Group::of(FN));
    reg.target(main, "garden lounge (north)", &[[Int(165), Int(218)]], Group::of(FN));
    reg.target_w(
        main,
        "portal (through the sliding opening)",
        &[[INT_X + 8, py::sum(PORTAL_DOOR) / 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    reg.target_w(
        main,
        "east wing (through the sliding opening)",
        &[[PORTAL_X1 + 6, py::sum(WING_DOOR) / 2]],
        CLEAR_PRIMARY,
        Group::of(FN),
    );
    let faint_arrow =
        &format!("stroke=\"{GLASS}\" stroke-width=\"1.6\" stroke-dasharray=\"5 4\" marker-end=\"url(#arr_faint)\"");
    for x in [160, 172, 184] {
        let x = Num::Int(x);
        out.push(v.path([x, Int(-6)], [x, Int(5)], faint_arrow));
        out.push(v.path([x, Int(235)], [x, Int(246)], faint_arrow));
    }

    // east wing tables
    out.extend(dining_plan(
        reg,
        v,
        &[("east wing table", DINING_WING.as_slice())],
        false,
    ));

    // façades: glass + kinetic fins on interior and east wing; railings on the portal ends
    let g = GLASS_IN;
    out.extend(facade_fins(v, g, g, g, PLATE - g, (-1, 0)));
    out.extend(facade_fins(v, g, PLATE - g, INT_X, PLATE - g, (0, 1)));
    out.extend(facade_fins(v, g, g, INT_X, g, (0, -1)));
    out.extend(facade_fins(v, PORTAL_X1, PLATE - g, PLATE - g, PLATE - g, (0, 1)));
    out.extend(facade_fins(v, PORTAL_X1, g, PLATE - g, g, (0, -1)));
    out.extend(facade_fins(v, PLATE - g, g, PLATE - g, PLATE - g, (1, 0)));
    for (x, [d0, d1]) in [(INT_X, PORTAL_DOOR), (PORTAL_X1, WING_DOOR)] {
        for (a, b) in [(g, d0), (d1, PLATE - g)] {
            out.push(v.line(x, a, x, b, attrs![stroke = GLASS, stroke_width = 3]));
        }
        for yy in py::range(py::int(g) + 8, PLATE - py::int(g), Int(8)) {
            if !(d0 <= yy && yy <= d1) {
                out.push(v.line(x - 0.8, yy, x + 0.8, yy, attrs![stroke = GLASS, stroke_width = 1.6]));
            }
        }
        // sliding panels parked beside the opening
        out.push(v.line(
            x - PANEL_OFFSET,
            d0 - (d1 - d0) / 2,
            x - PANEL_OFFSET,
            d0,
            attrs![stroke = GLASS, stroke_width = 1.4],
        ));
        out.push(v.line(
            x - PANEL_OFFSET,
            d1,
            x - PANEL_OFFSET,
            d1 + (d1 - d0) / 2,
            attrs![stroke = GLASS, stroke_width = 1.4],
        ));
        reg.wall_with_openings(main, [x - 0.5, g, x + 0.5, PLATE - g], &[[d0, d1]], false);
    }
    for yy in [BALUSTRADE_INSET, PLATE - BALUSTRADE_INSET] {
        out.push(v.line(INT_X, yy, PORTAL_X1, yy, attrs![stroke = INK, stroke_width = 1.4]));
        for xx in py::range(INT_X, PORTAL_X1 + 1, Int(4)) {
            out.push(v.circle(xx, yy, 0.45, attrs![fill = INK]));
        }
    }
}
