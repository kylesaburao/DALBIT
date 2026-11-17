//! Plan 03, the section A-A (render_plan.py:3499 to 3657: `avatar` and `section`). It draws only: nothing here
//! registers in the clearance registries.

use crate::consts::{
    AVATAR_H, AXIS_X, BALUSTRADE_H, BLACK, BRASS, CABANA, CABANA_BAND, CABANA_X, CHANNEL_DROP, CHANNELS, CLUB_INK,
    COL_INSET, COL_R, CORE, CROSS, CROSS_ARM, CROSS_SPAN, DARK_STONE, FAINT, FLIGHT_W, GLASS, GLASS_IN, HOOD_R,
    HOOD_RING_T, HOOD_Z, INK, INT_X, LANDING_SLAB, LANDING_Y, LAWN, LAWN_RECT, LAWN_RISE, LIGHT, LOUNGE_SOFA_H,
    LOUNGE_SOFA_X, LOUNGE_TABLE_H, LOUNGE_TABLE_X, OAK, PAPER, PEDESTAL_W, PLANT, PLANTER_H, PLANTER_X, PLATE, POCHE,
    PORTAL_X1, RAFT_T, SEAT_PITCH, SHAFT, SLAT_DEPTH, SLAT_PITCH, SOUTH_RAFT, SOUTH_TABLE_X, SPEAK_DOOR, SPEAKEASY,
    TABLE_DEPTH, TABLE_TOP_T, TABLE_TOP_Z, TERRACE_X, VENT_T, VENT_Z, VOID, WALNUT, WATER_EDGE, WING_RAFT,
    WING_TABLE_X, Z_DECK_BOT, Z_DECK_TOP, Z_LANDING, Z_LOWER, Z_LOWER_CEIL, Z_MAIN, Z_RAFT, Z_SOFFIT,
};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::svg::View;
use crate::{attrs, text};

/// A table, hood and pedestal's dark stone.
const TABLE_STONE: &str = "#3d3a37";

/// render_plan.py:3499 `avatar`: a standing figure (head, torso, two legs) at stud x, standing on z.
#[must_use]
pub fn avatar(v: &View, x: Num, z: Num, sc_fill: &'static str) -> Vec<String> {
    let h = AVATAR_H;
    vec![
        v.circle(x, z + h - 0.65, 0.65, attrs![fill = sc_fill]),
        v.rect(x - 0.8, z + 2.6, x + 0.8, z + h - 1.4, attrs![fill = sc_fill]),
        v.rect(x - 0.7, z, x - 0.1, z + 2.6, attrs![fill = sc_fill]),
        v.rect(x + 0.1, z, x + 0.7, z + 2.6, attrs![fill = sc_fill]),
    ]
}

/// The tower hint lines and the elevation beyond the cut (the core face, the columns, the cross column).
fn beyond_the_cut(v: &View, out: &mut Vec<String>) {
    let w = PLATE;
    for z in [*Z_DECK_TOP + 4, *Z_DECK_TOP + 8] {
        out.push(v.line(-4, z, w + 4, z, attrs![stroke = FAINT, stroke_width = 1]));
    }
    for z in [Z_DECK_BOT - 4, Z_DECK_BOT - 8] {
        out.push(v.line(-4, z, w + 4, z, attrs![stroke = FAINT, stroke_width = 1]));
    }
    out.push(text!(
        v,
        w / 2,
        *Z_DECK_TOP + 6,
        "TOWER FLOORS ABOVE",
        size = 9,
        fill = FAINT,
        spacing = 2
    ));
    out.push(text!(
        v,
        w / 2,
        Z_DECK_BOT - 6,
        "TOWER FLOORS BELOW",
        size = 9,
        fill = FAINT,
        spacing = 2
    ));

    out.push(v.rect(
        CORE[0],
        Z_LOWER,
        CORE[2],
        *Z_SOFFIT,
        attrs![fill = "#ddd6ca", stroke = FAINT, stroke_width = 1],
    ));
    out.push(v.rect(*AXIS_X - 6, Z_MAIN, *AXIS_X + 6, Z_MAIN + 10, attrs![fill = DARK_STONE]));
    for x in [COL_INSET, w - COL_INSET] {
        out.push(v.rect(
            x - COL_R,
            Z_LOWER,
            x + COL_R,
            *Z_SOFFIT,
            attrs![fill = "url(#conc_lt)", stroke = FAINT, stroke_width = 1],
        ));
    }

    let cx = CROSS[0];
    out.push(v.rect(
        cx - CROSS_SPAN / 2,
        Z_LOWER,
        cx + CROSS_SPAN / 2,
        *Z_SOFFIT,
        attrs![fill = "url(#conc_lt)", stroke = FAINT, stroke_width = 1],
    ));
    out.push(v.rect(
        cx - *CROSS_ARM / 2,
        Z_LOWER,
        cx + *CROSS_ARM / 2,
        *Z_SOFFIT,
        attrs![fill = "none", stroke = FAINT, stroke_width = 1],
    ));
}

/// The lower floor, the speakeasy at the cut, the mega-decks and the floor slab.
fn floors_and_decks(v: &View, out: &mut Vec<String>) {
    let w = PLATE;
    out.push(v.rect(
        5,
        Z_LOWER,
        INT_X,
        Z_LOWER_CEIL,
        attrs![fill = "#cbc1b2", fill_opacity = "0.55"],
    ));
    out.push(v.rect(INT_X, Z_LOWER, w - 5, Z_LOWER_CEIL, attrs![fill = SPEAKEASY]));
    out.push(v.rect(168, Z_LOWER, 208, Z_LOWER + 9, attrs![fill = LIGHT, opacity = "0.5"]));
    out.push(v.rect(
        SPEAK_DOOR[0],
        Z_LOWER,
        SPEAK_DOOR[1],
        Z_LOWER + 10,
        attrs![fill = "none", stroke = WALNUT, stroke_width = 1.2],
    ));
    out.push(v.rect(3, Z_LOWER, 5, Z_LOWER_CEIL, attrs![fill = POCHE]));
    out.push(v.rect(w - 5, Z_LOWER, w - 3, Z_LOWER_CEIL, attrs![fill = POCHE]));
    out.push(v.rect(INT_X, Z_LOWER, INT_X + 2, Z_LOWER_CEIL, attrs![fill = POCHE]));
    out.push(v.rect(36, Z_LOWER, 37, Z_LOWER_CEIL, attrs![fill = POCHE]));

    out.push(v.rect(
        0,
        Z_DECK_BOT,
        w,
        Z_LOWER,
        attrs![fill = "url(#deck)", stroke = POCHE, stroke_width = 1.5],
    ));
    out.push(v.rect(
        0,
        *Z_SOFFIT,
        w,
        *Z_DECK_TOP,
        attrs![fill = "url(#deck)", stroke = POCHE, stroke_width = 1.5],
    ));
    for z in [(Z_DECK_BOT + Z_LOWER) / 2, (*Z_SOFFIT + *Z_DECK_TOP) / 2] {
        out.push(v.line(-0.6, z, -0.6, z, attrs![stroke = BRASS, stroke_width = 2]));
    }
    out.push(v.rect(0, Z_LOWER_CEIL, VOID[0], Z_MAIN, attrs![fill = POCHE]));
    out.push(v.rect(VOID[2], Z_LOWER_CEIL, w, Z_MAIN, attrs![fill = POCHE]));
}

/// The light shaft, the stair's two flights cut on `sec_y`, the balustrades and the water channels.
fn shaft_stair_channels(v: &View, out: &mut Vec<String>, sec_y: Num) {
    out.push(v.rect(
        SHAFT[0],
        Z_LOWER,
        SHAFT[2],
        *Z_SOFFIT,
        attrs![fill = LIGHT, filter = "url(#glow)", opacity = "0.75"],
    ));
    out.push(v.rect(
        SHAFT[0],
        Z_LOWER,
        SHAFT[2],
        *Z_SOFFIT,
        attrs![fill = "url(#shaft_v)", stroke = "#e0a948", stroke_width = 1],
    ));

    let [[w0, w1], [e0, e1]] = *FLIGHT_W;
    let run = VOID[3] - LANDING_Y;
    let z_land = *Z_LANDING;
    let zw = z_land + (sec_y - LANDING_Y) / run * (Z_MAIN - z_land);
    let ze = z_land - (sec_y - LANDING_Y) / run * (z_land - Z_LOWER);
    out.push(v.rect(
        w0,
        zw,
        w1,
        Z_MAIN,
        attrs![fill = "none", stroke = FAINT, stroke_width = 1],
    ));
    for z in py::range(py::int(zw) + 1, Z_MAIN, Int(1)) {
        out.push(v.line(w0, z, w1, z, attrs![stroke = FAINT, stroke_width = 0.7]));
    }
    out.push(v.rect(w0, zw - LANDING_SLAB, w1, zw, attrs![fill = POCHE]));
    out.push(v.rect(
        e0,
        Z_LOWER,
        e1,
        ze,
        attrs![fill = "none", stroke = FAINT, stroke_width = 1],
    ));
    for z in py::range(py::int(Z_LOWER) + 1, py::int(ze) + 1, Int(1)) {
        out.push(v.line(e0, z, e1, z, attrs![stroke = FAINT, stroke_width = 0.7]));
    }
    out.push(v.rect(e0, ze - LANDING_SLAB, e1, ze, attrs![fill = POCHE]));
    for x in [VOID[0], VOID[2]] {
        out.push(v.line(
            x,
            Z_MAIN,
            x,
            Z_MAIN + BALUSTRADE_H,
            attrs![stroke = GLASS, stroke_width = 2],
        ));
    }

    for [a, _, c, _] in *CHANNELS {
        out.push(v.rect(a, Z_MAIN - CHANNEL_DROP, c, Z_MAIN, attrs![fill = PAPER]));
        out.push(v.line(
            a,
            Z_MAIN - CHANNEL_DROP,
            c,
            Z_MAIN - CHANNEL_DROP,
            attrs![stroke = WATER_EDGE, stroke_width = 1.6],
        ));
    }
}

/// The façade glass and fins, the portal glass and the soffit slats.
fn glass_and_slats(v: &View, out: &mut Vec<String>) {
    for (x, nx) in [(GLASS_IN, Int(-1)), (PLATE - GLASS_IN, Int(1))] {
        out.push(v.line(x, Z_MAIN, x, *Z_SOFFIT, attrs![stroke = GLASS, stroke_width = 2.4]));
        for z in py::range(Z_LOWER, *Z_SOFFIT, Int(4)) {
            out.push(v.line(
                x + nx * 0.4,
                z,
                x + nx * 2.8,
                z + 1.2,
                attrs![stroke = "#7d756b", stroke_width = 1.4],
            ));
        }
    }
    for x in [INT_X, PORTAL_X1] {
        out.push(v.line(x, Z_MAIN, x, *Z_SOFFIT, attrs![stroke = GLASS, stroke_width = 2.4]));
    }
    for x in py::range(INT_X + SLAT_PITCH, PORTAL_X1, SLAT_PITCH) {
        out.push(v.line(
            x,
            *Z_SOFFIT - SLAT_DEPTH,
            x,
            *Z_SOFFIT,
            attrs![stroke = OAK, stroke_width = 1.4],
        ));
    }
}

/// The oak rafts with their hoods and tables, the lounge, the portal's planting and cabana, the lower floor's
/// furniture and the terrace grill.
fn rafts_and_furniture(v: &View, out: &mut Vec<String>) {
    let [hz0, hz1] = HOOD_Z;
    let top_half = SEAT_PITCH * 3 / 2;
    let rafts: [(Num, Num, Vec<Num>); 2] = [
        (SOUTH_RAFT[0], SOUTH_RAFT[2], SOUTH_TABLE_X.to_vec()),
        (WING_RAFT[0], WING_RAFT[2], vec![WING_TABLE_X]),
    ];
    for (a, b, xs) in rafts {
        out.push(v.rect(
            a,
            *Z_RAFT,
            b,
            *Z_RAFT + RAFT_T,
            attrs![fill = OAK, stroke = WALNUT, stroke_width = 0.8],
        ));
        for x in xs {
            out.push(v.line(x, Z_MAIN + hz1, x, *Z_RAFT, attrs![stroke = INK, stroke_width = 1]));
            out.push(v.rect(x - HOOD_R, Z_MAIN + hz0, x + HOOD_R, Z_MAIN + hz1, attrs![fill = BLACK]));
            out.push(v.rect(
                x - HOOD_R,
                Z_MAIN + hz0,
                x + HOOD_R,
                Z_MAIN + hz0 + HOOD_RING_T,
                attrs![fill = BRASS],
            ));
            out.push(v.rect(
                x - top_half,
                Z_MAIN + TABLE_TOP_Z,
                x + top_half,
                Z_MAIN + TABLE_TOP_Z + TABLE_TOP_T,
                attrs![fill = TABLE_STONE],
            ));
            out.push(v.rect(
                x - PEDESTAL_W / 2,
                Z_MAIN,
                x + PEDESTAL_W / 2,
                Z_MAIN + TABLE_TOP_Z,
                attrs![fill = TABLE_STONE],
            ));
        }
    }
    for [a, b] in LOUNGE_SOFA_X {
        out.push(v.rect(
            a,
            Z_MAIN,
            b,
            Z_MAIN + LOUNGE_SOFA_H,
            attrs![fill = "#efe7d8", stroke = INK, stroke_width = 0.8],
        ));
    }
    out.push(v.rect(
        LOUNGE_TABLE_X[0],
        Z_MAIN,
        LOUNGE_TABLE_X[1],
        Z_MAIN + LOUNGE_TABLE_H,
        attrs![fill = OAK],
    ));
    out.push(v.rect(
        LAWN_RECT[0],
        Z_MAIN,
        LAWN_RECT[2],
        Z_MAIN + LAWN_RISE,
        attrs![fill = LAWN],
    ));
    let ch = CABANA / 2;
    out.push(v.rect(
        *CABANA_X - ch,
        Z_MAIN,
        *CABANA_X + ch,
        Z_MAIN + CABANA,
        attrs![fill = "none", stroke = OAK, stroke_width = 1.8],
    ));
    out.push(v.rect(
        *CABANA_X - ch,
        Z_MAIN + CABANA - CABANA_BAND,
        *CABANA_X + ch,
        Z_MAIN + CABANA,
        attrs![fill = OAK],
    ));
    for tx in [Int(108), Int(130)] {
        out.push(v.rect(tx - 3, Z_LOWER, tx + 3, Z_LOWER + 1.4, attrs![fill = TABLE_STONE]));
        for dx in [Float(-5.5), Float(5.5)] {
            out.push(v.rect(
                tx + dx - 1.3,
                Z_LOWER,
                tx + dx + 1.3,
                Z_LOWER + 1.8,
                attrs![fill = WALNUT],
            ));
        }
    }
    let pmid = (PLANTER_X[0] + PLANTER_X[1]) / 2;
    out.push(v.rect(
        PLANTER_X[0],
        Z_MAIN,
        PLANTER_X[1],
        Z_MAIN + PLANTER_H,
        attrs![fill = PLANT],
    ));
    out.push(v.line(
        pmid,
        Z_MAIN + PLANTER_H,
        pmid,
        Z_MAIN + 13,
        attrs![stroke = "#5a4a3a", stroke_width = 1.4],
    ));
    out.push(v.circle(
        pmid,
        Z_MAIN + 16,
        4.5,
        attrs![fill = "#86a465", stroke = "#4f6b3b", stroke_width = 0.8],
    ));
    let td = TABLE_DEPTH / 2;
    out.push(v.rect(
        TERRACE_X - td,
        Z_MAIN + TABLE_TOP_Z,
        TERRACE_X + td,
        Z_MAIN + TABLE_TOP_Z + TABLE_TOP_T,
        attrs![fill = TABLE_STONE],
    ));
    out.push(v.rect(
        TERRACE_X - td,
        Z_MAIN + VENT_Z,
        TERRACE_X + td,
        Z_MAIN + VENT_Z + VENT_T,
        attrs![fill = BLACK],
    ));
    out.push(v.rect(137, Z_LOWER, 141, Z_LOWER + 4.5, attrs![fill = WALNUT]));
    out.push(v.rect(14, Z_LOWER + 3, 26, Z_LOWER + 3.8, attrs![fill = TABLE_STONE]));

    for (x, z) in [
        (26, Z_MAIN),
        (127, Z_MAIN),
        (150, Z_MAIN),
        (212, Z_MAIN),
        (112, Z_LOWER),
        (102, Z_LOWER),
    ] {
        out.extend(avatar(v, Int(x), z, INK));
    }
}

/// The zone labels and the level marks down the right edge.
fn labels_and_levels(v: &View, out: &mut Vec<String>) {
    let w = PLATE;
    out.push(text!(
        v,
        30,
        Z_MAIN + 34,
        "MAIN FLOOR",
        size = 10,
        weight = 700,
        spacing = 2
    ));
    out.push(text!(
        v,
        30,
        Z_MAIN + 30.5,
        "48 clear · one volume",
        size = 8,
        fill = FAINT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        172,
        Z_MAIN + 34,
        "WIND PORTAL",
        size = 10,
        weight = 700,
        spacing = 2
    ));
    out.push(text!(
        v,
        172,
        Z_MAIN + 30.5,
        "open air",
        size = 8,
        fill = FAINT,
        spacing = 0.5
    ));
    out.push(text!(
        v,
        220,
        Z_MAIN + 34,
        "EAST WING",
        size = 9,
        weight = 700,
        spacing = 1.5
    ));
    out.push(text!(
        v,
        118,
        Z_LOWER + 11,
        "LOWER FLOOR · 16",
        size = 9,
        weight = 700,
        spacing = 1.5
    ));
    out.push(text!(
        v,
        188,
        Z_LOWER + 12.5,
        "UMBRA · SPEAKEASY",
        size = 9,
        weight = 700,
        fill = CLUB_INK,
        spacing = 2,
        halo = false
    ));
    out.push(text!(
        v,
        188,
        Z_LOWER + 10.5 - 0.5,
        "ECLIPSE beyond the wall",
        size = 7,
        fill = "#b9a98f",
        spacing = 0.4,
        halo = false
    ));
    out.push(text!(
        v,
        w / 2,
        (*Z_SOFFIT + *Z_DECK_TOP) / 2,
        "MEGA-DECK · structural junction · 12 deep",
        size = 9,
        weight = 700,
        fill = "#f3efe7",
        spacing = 1.5,
        halo = false
    ));
    out.push(text!(
        v,
        w / 2,
        (Z_DECK_BOT + Z_LOWER) / 2,
        "MEGA-DECK · 12 deep",
        size = 9,
        weight = 700,
        fill = "#f3efe7",
        spacing = 1.5,
        halo = false
    ));
    out.push(text!(
        v,
        *AXIS_X,
        Z_MAIN + 30,
        "LIGHT SHAFT",
        size = 8,
        weight = 700,
        rotate = -90,
        fill = "#7a4e12",
        halo = false
    ));
    out.push(text!(
        v,
        122,
        *Z_RAFT + 3,
        &format!("oak raft +{} · hoods", *Z_RAFT),
        size = 7.5,
        fill = WALNUT,
        spacing = 0.5
    ));

    let levels = [
        (*Z_DECK_TOP, "+80  deck top"),
        (*Z_SOFFIT, "+68  soffit"),
        (*Z_RAFT, "+44  rafts"),
        (Z_MAIN, "+20  main FFL"),
        (Z_LOWER_CEIL, "+16  lower ceiling"),
        (Z_LOWER, "±0  lower FFL"),
        (Z_DECK_BOT, "−12  deck bottom"),
    ];
    for (z, t) in levels {
        out.push(v.line(w + 2, z, w + 8, z, attrs![stroke = INK, stroke_width = 1]));
        out.push(v.poly(&[[w + 4, z], [w + 3, z + 1.2], [w + 5, z + 1.2]], attrs![fill = INK]));
        out.push(text!(
            v,
            w + 9,
            z,
            t,
            size = 9,
            anchor = "start",
            weight = 600,
            spacing = 0.3
        ));
    }
}

/// render_plan.py:3507 `section`: plan 03's elements for the cut at `sec_y`.
#[must_use]
pub fn section(v: &View, sec_y: Num) -> Vec<String> {
    let mut out = Vec::new();
    beyond_the_cut(v, &mut out);
    floors_and_decks(v, &mut out);
    shaft_stair_channels(v, &mut out, sec_y);
    glass_and_slats(v, &mut out);
    rafts_and_furniture(v, &mut out);
    labels_and_levels(v, &mut out);
    out
}
