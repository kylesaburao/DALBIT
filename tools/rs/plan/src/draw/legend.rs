//! The sheet's legend, the key-dimensions notes and the north arrow with its scale bar (render_plan.py:3659 to 3736:
//! `legend`, `notes` and `north_scale`). They draw at sheet pixels, with no view, and register nothing.

use crate::consts::{
    AVATAR_H, BLACK, BRASS, CLEAR_AISLE, CLEAR_COLUMN, CLEAR_PRIMARY, CLUB, CROSS_ARM, CROSS_SPAN, EMBER, FAINT, GLASS,
    INK, INT_X, LIGHT, OAK, PAPER, PIT_DEPTH, PLANT, POCHE, PORTAL_X1, VIP_RISE, WATER, WATER_EDGE, Z_MAIN, Z_RAFT,
    Z_SOFFIT,
};
use crate::num::Num;
use crate::stext;

/// The legend's rows per column.
const ROWS: i64 = 6;
/// The legend's column pitch in pixels.
const COLUMN_PITCH: i64 = 330;
/// The legend's row pitch in pixels.
const ROW_PITCH: i64 = 30;

/// One legend row's swatch: what `legend`'s `sw` dict holds under the key `k`, at pixel `(cx, cy)`.
///
/// # Panics
/// On a key the legend does not hold (`KeyError` in Python).
fn swatch(k: &str, cx: Num, cy: Num) -> String {
    match k {
        "col" => format!(
            "<circle cx=\"{}\" cy=\"{}\" r=\"11\" fill=\"url(#conc)\" stroke=\"{POCHE}\" stroke-width=\"2\"/>",
            cx + 14,
            cy - 4
        ),
        "cross" => format!(
            "<path d=\"M{},{} h10 v8 h8 v10 h-8 v8 h-10 v-8 h-8 v-10 h8 z\" fill=\"url(#conc)\" stroke=\"{POCHE}\" \
             stroke-width=\"2\"/>",
            cx + 9,
            cy - 16
        ),
        "poche" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"{POCHE}\"/>",
            cy - 14
        ),
        "glass" => {
            let mut s = format!(
                "<line x1=\"{cx}\" y1=\"{}\" x2=\"{}\" y2=\"{}\" stroke=\"{GLASS}\" stroke-width=\"3\"/>",
                cy - 5,
                cx + 28,
                cy - 5
            );
            for d in [4, 14, 24] {
                s += &format!(
                    "<line x1=\"{}\" y1=\"{}\" x2=\"{}\" y2=\"{}\" stroke=\"#7d756b\" stroke-width=\"2\"/>",
                    cx + d,
                    cy - 5,
                    cx + d - 4,
                    cy + 3
                );
            }
            s
        }
        "raft" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"{OAK}\" fill-opacity=\"0.1\" \
             stroke=\"{OAK}\" stroke-width=\"2\" stroke-dasharray=\"6 3\"/>",
            cy - 14
        ),
        "grill" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"15\" fill=\"#3d3a37\"/>\
             <circle cx=\"{}\" cy=\"{}\" r=\"7\" fill=\"none\" stroke=\"{BLACK}\" stroke-width=\"3\"/>\
             <circle cx=\"{}\" cy=\"{}\" r=\"7\" fill=\"none\" stroke=\"{BRASS}\" stroke-width=\"1\"/>\
             <circle cx=\"{}\" cy=\"{}\" r=\"3.5\" fill=\"{EMBER}\"/>",
            cy - 12,
            cx + 14,
            cy - 4.5,
            cx + 14,
            cy - 4.5,
            cx + 14,
            cy - 4.5
        ),
        "vent" => format!(
            "<rect x=\"{}\" y=\"{}\" width=\"16\" height=\"24\" fill=\"#3d3a37\"/>\
             <rect x=\"{}\" y=\"{}\" width=\"3\" height=\"20\" fill=\"{BLACK}\"/>",
            cx + 6,
            cy - 16,
            cx + 12.5,
            cy - 14
        ),
        "water" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"14\" fill=\"{WATER}\" stroke=\"{WATER_EDGE}\"/>\
             <rect x=\"{}\" y=\"{}\" width=\"8\" height=\"10\" fill=\"{BLACK}\"/>",
            cy - 12,
            cx + 10,
            cy - 10
        ),
        "light" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"{LIGHT}\" stroke=\"#e0a948\"/>",
            cy - 14
        ),
        "lawn" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"url(#lawn)\" stroke=\"{PLANT}\"/>",
            cy - 14
        ),
        "brass" => format!(
            "<line x1=\"{cx}\" y1=\"{}\" x2=\"{}\" y2=\"{}\" stroke=\"{BRASS}\" stroke-width=\"4\"/>",
            cy - 5,
            cx + 28,
            cy - 5
        ),
        "club" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"{CLUB}\"/>\
             <rect x=\"{}\" y=\"{}\" width=\"8\" height=\"8\" fill=\"{LIGHT}\" opacity=\"0.3\"/>\
             <rect x=\"{}\" y=\"{}\" width=\"8\" height=\"6\" fill=\"{LIGHT}\" opacity=\"0.3\"/>",
            cy - 14,
            cx + 4,
            cy - 10,
            cx + 16,
            cy - 4
        ),
        "mech" => format!(
            "<rect x=\"{cx}\" y=\"{}\" width=\"28\" height=\"18\" fill=\"url(#mech)\" stroke=\"{FAINT}\"/>",
            cy - 14
        ),
        _ => panic!("KeyError: {k:?}"),
    }
}

/// render_plan.py:3659 `legend`: the swatches and their captions, two columns of six, from `(x, y)`.
#[must_use]
pub fn legend(x: impl Into<Num>, y: impl Into<Num>) -> Vec<String> {
    let (x, y) = (x.into(), y.into());
    let items: [(&str, String); 12] = [
        ("col", "Mega-column Ø16 · raw board-formed".to_owned()),
        ("cross", "Cruciform centre column · arms 16".to_owned()),
        ("poche", "Core walls / cut structure".to_owned()),
        ("glass", "Glass + kinetic fins".to_owned()),
        ("raft", format!("Oak raft overhead (+{})", *Z_RAFT)),
        ("grill", "Grill table · 6 seats · hood (pendant)".to_owned()),
        ("vent", "Terrace grill · horizontal vent".to_owned()),
        ("water", "Water channel + stone cubes".to_owned()),
        ("light", "Light shaft (+0 → +68)".to_owned()),
        ("lawn", "Lawn / planting".to_owned()),
        ("brass", "Brass accent".to_owned()),
        ("club", "ECLIPSE night club / UMBRA speakeasy · dim".to_owned()),
    ];
    let mut out = vec![stext!(x, y, "LEGEND", size = 13, weight = 700, spacing = 3)];
    for (i, (k, t)) in (0_i64..).zip(items) {
        let cx = x + (i / ROWS) * COLUMN_PITCH;
        let cy = y + 30 + (i % ROWS) * ROW_PITCH;
        out.push(swatch(k, cx, cy));
        out.push(stext!(cx + 40, cy, &t, size = 12.5, weight = 500, spacing = 0.3));
    }
    out
}

/// render_plan.py:3700 `notes`: the key dimensions and decisions, one labelled line each, from `(x, y)`.
#[must_use]
pub fn notes(x: impl Into<Num>, y: impl Into<Num>) -> Vec<String> {
    let (x, y) = (x.into(), y.into());
    let lines: [(&str, String); 12] = [
        (
            "STRUCTURE",
            format!(
                "8 ring mega-columns Ø16 at grid A/B/C × 1/2/3, inset 20 · cruciform centre column at B2 (arms {}, span {})",
                *CROSS_ARM, CROSS_SPAN
            ),
        ),
        ("", "12-deep mega-decks above and below".to_owned()),
        (
            "",
            "Core 48 × 48 (lifts, fire stair, service lift) · no other columns in the plate".to_owned(),
        ),
        (
            "HEIGHTS",
            format!(
                "Datum = lower floor ±0 · main floor +{} (48 clear) · rafts +{} · soffit +{} · pit −{} · VIP +{} (1-stud risers)",
                Z_MAIN, *Z_RAFT, *Z_SOFFIT, PIT_DEPTH, VIP_RISE
            ),
        ),
        (
            "DOORS",
            "10 high · 14 sliding (portal, wing) · 12 double (core, bar) · 8 (club, service) · 6 (hidden)".to_owned(),
        ),
        (
            "ARRIVAL",
            "Spawn lift lobby → hall → monolithic stair on the axis → split water channels → DJ, back to the façade"
                .to_owned(),
        ),
        (
            "DINING",
            "Main-floor grill tables seat 6 (12 × 6 stone top, one grill + hood) · lower private rooms seat 4"
                .to_owned(),
        ),
        (
            "AXIS",
            "Entrance axis on the core centreline, between grid A and B, so the view runs clear of grid-B columns"
                .to_owned(),
        ),
        (
            "PORTAL",
            format!(
                "Open-air passage {} wide · 14-wide sliding openings in from the hall and on into the wing · open ends: glass balustrade, the updraft past it",
                PORTAL_X1 - INT_X
            ),
        ),
        (
            "LOWER",
            "Glass bar south of the stair (walk under the landing) · communal grill · private rooms (4) · club: 2-stage door → sunken dance pit, DJ at the façade wall (top ⅔) · UMBRA speakeasy (bottom ⅓): hidden doors from the bar lounge and from ECLIPSE".to_owned(),
        ),
        (
            "CLEARANCE",
            format!(
                "Primary routes ≥ {CLEAR_PRIMARY} · aisles ≥ {CLEAR_AISLE} · furniture and room walls ≥ {CLEAR_COLUMN} from every column · every seat/door reachable (flood-fill)"
            ),
        ),
        (
            "UNITS",
            format!("Studs · avatar-adjusted scale (avatar ≈ {AVATAR_H}) · 4-stud planning grid"),
        ),
    ];
    let mut out = vec![stext!(
        x,
        y,
        "KEY DIMENSIONS & DECISIONS",
        size = 13,
        weight = 700,
        spacing = 3
    )];
    for (i, (k, t)) in (0_i64..).zip(lines) {
        let yy = y + 30 + i * 21;
        out.push(stext!(x, yy, k, size = 11.5, weight = 700, fill = BRASS, spacing = 1.5));
        out.push(stext!(x + 92, yy, &t, size = 12.5, weight = 500, spacing = 0.2));
    }
    out
}

/// render_plan.py:3723 `north_scale`: the north arrow at `(x, y)` and a four-block scale bar beside it, `sc` pixels
/// per stud.
#[must_use]
pub fn north_scale(x: impl Into<Num>, y: impl Into<Num>, sc: Num) -> Vec<String> {
    let (x, y) = (x.into(), y.into());
    let mut out = vec![
        format!("<g transform=\"translate({x},{y})\">"),
        "<circle cx=\"0\" cy=\"0\" r=\"30\" fill=\"none\" stroke=\"#25221f\" stroke-width=\"1.5\"/>".to_owned(),
        format!("<path d=\"M0,-26 L9,10 L0,4 L-9,10 z\" fill=\"{INK}\"/>"),
        stext!(0, -38, "N", size = 16, anchor = "middle", weight = 800),
        "</g>".to_owned(),
    ];
    let (sx, sy) = (x + 70, y + 8);
    for i in 0..4 {
        out.push(format!(
            "<rect x=\"{}\" y=\"{sy}\" width=\"{}\" height=\"8\" fill=\"{}\" stroke=\"{INK}\" stroke-width=\"1\"/>",
            crate::pyfmt::fixed(sx + i * 10 * sc, 1),
            crate::pyfmt::fixed(10 * sc, 1),
            if i % 2 == 0 { INK } else { PAPER }
        ));
    }
    for i in 0..5 {
        out.push(stext!(
            sx + i * 10 * sc,
            sy + 26,
            &(i * 10).to_string(),
            size = 11,
            anchor = "middle",
            weight = 600
        ));
    }
    out.push(stext!(
        sx + 40 * sc + 14,
        sy + 8,
        "studs (plan 01)",
        size = 11,
        weight = 600
    ));
    out
}
