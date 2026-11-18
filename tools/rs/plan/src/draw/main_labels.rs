//! The main floor's labels, grid, dimension strings and section mark (render_plan.py:2699 to 2763, the end of
//! `main_plan`).

use crate::consts::{
    AXIS_X, BRASS, CABANA_X, CORE, CROSS, DJ_BRASS_Y, FAINT, GLASS, HOST_DESK, INK, INT_X, PAPER, PLATE, PORTAL_X1,
    RING, STAND_REACH, STAND_TOP, STAND_Y, TERRACE_X, VOID, WALNUT, Z_SOFFIT,
};
use crate::num::{Int, Num};
use crate::py;
use crate::svg::View;
use crate::{attrs, text};

/// `dim(x0, x1, y, label)` of the main floor's dimension strings.
fn dim(out: &mut Vec<String>, v: &View, x0: Num, x1: Num, y: Num, label: &str) {
    out.push(v.line(x0, y, x1, y, attrs![stroke = INK, stroke_width = 1]));
    for x in [x0, x1] {
        out.push(v.line(x, y - 1.6, x, y + 1.6, attrs![stroke = INK, stroke_width = 1]));
        out.push(v.line(x - 1, y - 1, x + 1, y + 1, attrs![stroke = INK, stroke_width = 1.8]));
    }
    out.push(text!(
        v,
        (x0 + x1) / 2,
        y + 2.6,
        label,
        size = 11,
        weight = 600,
        spacing = 0.5
    ));
}

/// The labels, the structural grid, the dimension strings and the section line; returns the section line's y.
pub fn labels(v: &View, out: &mut Vec<String>) -> Num {
    out.push(text!(v, 74, 191, "NORTH DINING", size = 14, weight = 700, spacing = 3));
    out.push(text!(
        v,
        127,
        53,
        "SOUTH DINING",
        size = 12,
        weight = 700,
        spacing = 2.5
    ));
    out.push(text!(
        v,
        121,
        142.5,
        "CORE-SIDE DINING",
        size = 10,
        weight = 700,
        spacing = 2
    ));
    out.push(text!(
        v,
        CROSS[0],
        CROSS[1],
        "CENTRE",
        size = 8,
        weight = 700,
        fill = PAPER,
        spacing = 1,
        halo = false
    ));
    out.push(text!(v, 17, 99, "LOUNGE", size = 13, weight = 700, spacing = 3));
    out.push(text!(
        v,
        17,
        95,
        "waiting · low oak + cream",
        size = 9,
        fill = FAINT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        21,
        140.8,
        "BUTCHER COUNTER",
        size = 8,
        weight = 700,
        fill = "#9a4f25",
        spacing = 1
    ));
    out.push(text!(v, 22, 152.5, "OPEN", size = 11, weight = 700, spacing = 2.5));
    out.push(text!(v, 22, 149.5, "KITCHEN", size = 11, weight = 700, spacing = 2.5));
    out.push(text!(
        v,
        21,
        171,
        "PASS → NORTH DINING",
        size = 8,
        fill = FAINT,
        spacing = 0.8
    ));
    out.push(text!(
        v,
        *AXIS_X,
        104,
        "ENTRANCE HALL",
        size = 13,
        weight = 700,
        spacing = 3
    ));
    out.push(text!(
        v,
        *AXIS_X,
        100,
        "48 clear to mega-deck soffit",
        size = 9,
        fill = FAINT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        (HOST_DESK[0] + HOST_DESK[2]) / 2,
        HOST_DESK[1] - 2.2,
        "HOST",
        size = 8,
        weight = 700,
        spacing = 1.5
    ));
    out.push(text!(
        v,
        *AXIS_X - 13,
        CORE[1] - 3.2,
        "wordmark",
        size = 7.5,
        fill = BRASS,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        *AXIS_X,
        47.5,
        "MONOLITHIC STAIR · board-formed",
        size = 9,
        weight = 700,
        spacing = 1
    ));
    out.push(text!(
        v,
        *AXIS_X,
        77,
        "LIGHT SHAFT",
        size = 8.5,
        weight = 700,
        rotate = -90,
        halo = false,
        fill = "#7a4e12"
    ));
    out.push(text!(
        v,
        *AXIS_X,
        (*DJ_BRASS_Y + py::min(STAND_Y[0], STAND_Y[1]) - STAND_TOP / 2 - STAND_REACH) / 2,
        "DJ · back to the façade",
        size = 10,
        weight = 700,
        spacing = 1.5
    ));
    out.push(text!(
        v,
        *AXIS_X,
        (STAND_Y[0] + STAND_Y[1]) / 2,
        "standing tables",
        size = 8.5,
        fill = FAINT,
        spacing = 0.4
    ));
    out.push(text!(v, 175, 218, "WIND PORTAL", size = 15, weight = 700, spacing = 4));
    out.push(text!(
        v,
        175,
        214,
        &format!("open air · oak-slat soffit +{}", *Z_SOFFIT),
        size = 9,
        fill = FAINT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        *CABANA_X,
        147,
        "LAWN",
        size = 10,
        weight = 700,
        fill = "#4f6b3b",
        spacing = 3
    ));
    out.push(text!(
        v,
        *CABANA_X,
        75,
        "CABANA",
        size = 7.5,
        fill = WALNUT,
        weight = 700,
        spacing = 1
    ));
    out.push(text!(
        v,
        TERRACE_X,
        199,
        "TERRACE GRILLS",
        size = 8,
        weight = 700,
        spacing = 1,
        rotate = -90
    ));
    out.push(text!(
        v,
        (INT_X + PORTAL_X1) / 2,
        97,
        "← sliding openings →",
        size = 7.5,
        fill = GLASS,
        weight = 700,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        (INT_X + PORTAL_X1) / 2,
        4.6,
        "glass balustrade + updraft",
        size = 7,
        fill = GLASS,
        weight = 700,
        spacing = 0.3
    ));
    out.push(text!(
        v,
        (INT_X + PORTAL_X1) / 2,
        PLATE - 4.6,
        "glass balustrade + updraft",
        size = 7,
        fill = GLASS,
        weight = 700,
        spacing = 0.3
    ));
    out.push(text!(v, 175, 33, "GARDEN LOUNGE", size = 9, weight = 700, spacing = 2));
    out.push(text!(
        v,
        233,
        120,
        "EAST WING · GLASS DINING PAVILION",
        size = 11,
        weight = 700,
        spacing = 2.5,
        rotate = -90
    ));
    out.push(text!(
        v,
        175,
        -10,
        "WIND",
        size = 9,
        fill = GLASS,
        weight = 700,
        spacing = 2
    ));
    out.push(text!(
        v,
        175,
        250,
        "WIND",
        size = 9,
        fill = GLASS,
        weight = 700,
        spacing = 2
    ));

    // ---- grid, dims, section mark
    for (i, x) in RING.iter().copied().enumerate() {
        out.push(v.line(
            x,
            -14,
            x,
            PLATE + 8,
            attrs![stroke = FAINT, stroke_width = 0.8, stroke_dasharray = "10 4 2 4"],
        ));
        out.push(v.circle(x, PLATE + 12, 4, attrs![fill = PAPER, stroke = INK, stroke_width = 1.2]));
        out.push(text!(
            v,
            x,
            PLATE + 12,
            &"ABC"[i..=i],
            size = 13,
            weight = 700,
            halo = false
        ));
    }
    for (i, y) in RING.iter().copied().enumerate() {
        out.push(v.line(
            -8,
            y,
            PLATE + 6,
            y,
            attrs![stroke = FAINT, stroke_width = 0.8, stroke_dasharray = "10 4 2 4"],
        ));
        out.push(v.circle(-12, y, 4, attrs![fill = PAPER, stroke = INK, stroke_width = 1.2]));
        out.push(text!(
            v,
            -12,
            y,
            &(i + 1).to_string(),
            size = 13,
            weight = 700,
            halo = false
        ));
    }

    dim(out, v, Int(0), INT_X, PLATE + 21, &format!("INTERIOR {INT_X}"));
    dim(
        out,
        v,
        INT_X,
        PORTAL_X1,
        PLATE + 21,
        &format!("PORTAL {}", PORTAL_X1 - INT_X),
    );
    dim(
        out,
        v,
        PORTAL_X1,
        PLATE,
        PLATE + 21,
        &format!("WING {}", PLATE - PORTAL_X1),
    );
    dim(
        out,
        v,
        Int(0),
        PLATE,
        PLATE + 28,
        &format!("FLOOR PLATE {PLATE} × {PLATE} studs"),
    );

    let sec_y = (VOID[1] + VOID[3]) / 2 + 4;
    out.push(v.line(
        -6,
        sec_y,
        PLATE + 4,
        sec_y,
        attrs![stroke = INK, stroke_width = 1.6, stroke_dasharray = "18 5 3 5"],
    ));
    for x in [Int(-6), PLATE + 4] {
        let ink = format!("stroke=\"{INK}\" stroke-width=\"2\" marker-end=\"url(#arr)\"");
        out.push(v.path([x, sec_y], [x, sec_y + 7], &ink));
        out.push(text!(v, x, sec_y - 3.5, "A", size = 15, weight = 800, halo = false));
    }
    sec_y
}
