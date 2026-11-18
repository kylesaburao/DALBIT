//! The clearance report: render_plan.py:3887 `_clearance_orig` (the original `clearance_report`) and its 5c3 wrapper
//! (:4230), which adds the restroom pairs, the lift lobby's benches and the main lobby's vitrine (:4262 `_vitrine_report`).
//!
//! # What it prints
//!
//! - Column clearance: every non-solid footprint (rects and round ones) to each column and the centre column's arms,
//!   the tightest six sorted by value, then level, name and column.
//! - Drink rings: every lower furniture piece to ECLIPSE's column drink rings, the tightest three.
//! - The named walking-width rows (`ok` or `LOW` against their need, without the 1e-6 the other reports allow).
//! - The restroom pairs: block, rooms, the three block rows and the two lobby bench gaps.
//! - The lobby vitrine against the north door's jamb, the core door's span and the call panels (Kit's
//!   `CallDistance`).
//!
//! Every gap is the Python's operations in the Python's order on the same doubles, so the sort and the printed digits
//! match.

use std::cmp::Ordering;
use std::io::{self, Write};

use super::gap::{max_num, min_f, min_num, rect_gap, tuple_repr, verdict};
use super::kit::Kit;
use crate::consts::{
    BAR_GLASS, BAR_STOOL_SET, BOOTH, BUTCHER, CHANNEL_CUBES, CHANNELS, CLEAR_AISLE, CLEAR_COLUMN, CLEAR_PRIMARY,
    CLUB_BANQUETTE_TABLES, CLUB_COCKTAIL_R, CLUB_COL_RING_R, CLUB_COL_RINGS, CLUB_HIGHTOPS, CLUB_SOFA_GROUPS,
    CLUB_SOFAS, CLUB_STANDING_TOPS, CLUB_VIP_DANCE, CLUB_WALL_LEDGES, COL_R, COLS, CORE, CORE_DOOR, CROSS, CROSS_ARM,
    CROSS_SPAN, DANCE, DJ_CLUB, INT_X, KITCHEN, KITCHEN_ISLAND, KITCHEN_PASS, KITCHEN_WEST, LIFT_DOOR, LIFT_SIZE,
    LOBBY, LOUNGE_PLINTH, LOUNGE_TREE, PIT_LEDGES, RING, ROOM_WALL, RR_BASIN_PITCH, RR_BLOCK_LOWER, RR_BLOCK_MAIN,
    SERVICE_BAR, SERVICE_FRONT, STAND_REACH, STAND_TOP, STAND_X, STAND_Y, STOOL_HALF, VESTIBULE, VIP_BOOTH_Y, VIP_GAP,
    VIP_HOST_STAND, VIP_LEDGE, VIP_RAIL_STOOL_Y, VIP_RAIL_T, VIP_RAIL_Y, VOID, WEST_ROOM_X, channel_cubes,
};
use crate::draw::eclipse::{hightop_box, ledge_box, pit_ledge_face, standing_box};
use crate::draw::furniture::lift_shafts;
use crate::draw::restrooms::{lobby_pieces, lobby_vitrine_spot, rr_fit, rr_rooms};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed, fixed_width, general, pad, width};
use crate::registry::{Kind, Level, Registry};
use crate::sector::{sector_dist, sector_rect_gap};

/// The column letters, west to east (`"ABC"`).
const COLUMN_LETTERS: &str = "ABC";
/// The level column's width in the report lines (`{level:5}`).
const LEVEL_WIDTH: usize = 5;
/// How many tightest column gaps print.
const TIGHTEST_COLUMNS: usize = 6;
/// How many tightest drink-ring gaps print.
const TIGHTEST_RINGS: usize = 3;
/// Python's tolerance under a need (`need - 1e-6`).
const TOLERANCE: f64 = 1e-6;
/// The lobby vitrine's footprint name (`_lobby_pieces`).
const VITRINE: &str = "lobby vitrine";
/// The lobby bench's footprint name (`_lobby_pieces`).
const BENCH: &str = "lobby bench";
/// The bar stools' y in the "bar door ↔ bar stools (inside)" row: the Python's inline literal in that row.
const BAR_STOOLS_Y: f64 = 27.1;

/// One measured pair: its gap and the three names Python sorts it by.
struct Gap {
    /// The plan distance.
    g: Num,
    /// The floor's name.
    level: &'static str,
    /// The footprint's name.
    name: String,
    /// What it is measured to.
    to: String,
}

/// Python's order of two `(g, level, name, to)` tuples.
fn cmp_gap(a: &Gap, b: &Gap) -> Ordering {
    py::order(&a.g, &b.g)
        .then_with(|| a.level.cmp(b.level))
        .then_with(|| a.name.cmp(&b.name))
        .then_with(|| a.to.cmp(&b.to))
}

/// The ring index of a column coordinate (`names[x]`, `rows[y]`: a dict keyed by value, the last index of equals).
///
/// # Panics
/// When the coordinate is not on the ring, as the dict lookup raises `KeyError`.
fn ring_index(v: Num) -> usize {
    RING.iter()
        .rposition(|&r| r == v)
        .unwrap_or_else(|| panic!("KeyError: {v}"))
}

/// A column's name: its letter by x and its number by y (`B3`).
fn column_name(x: Num, y: Num) -> String {
    let letter = COLUMN_LETTERS
        .chars()
        .nth(ring_index(x))
        .unwrap_or_else(|| panic!("IndexError: string index out of range"));
    format!("{letter}{}", ring_index(y) + 1)
}

/// `math.hypot(max(0, x0 - px, px - x1), max(0, y0 - py, py - y1))`: a point's distance to a rect.
fn point_rect_dist(r: &[Num; 4], px: Num, qy: Num) -> Num {
    let [x0, y0, x1, y1] = *r;
    Float(py::hypot(
        py::max_from(Int(0), [x0 - px, px - x1]),
        py::max_from(Int(0), [y0 - qy, qy - y1]),
    ))
}

/// The centre column's two arms (x0, y0, x1, y1).
fn arms() -> [[Num; 4]; 2] {
    let (a, b) = (*CROSS_ARM / 2, CROSS_SPAN / 2);
    let [cx, cy] = *CROSS;
    [[cx - a, cy - b, cx + a, cy + b], [cx - b, cy - a, cx + b, cy + a]]
}

/// Every non-solid footprint's gap to each column and to the centre column, in the Python's order (rects first, then
/// round footprints).
fn column_gaps(reg: &Registry) -> Vec<Gap> {
    let arms = arms();
    let mut gaps = Vec::new();
    for o in reg.obst.iter().filter(|o| o.kind != Kind::Solid) {
        let [x0, y0, x1, y1] = o.rect;
        for &[px, qy] in COLS.iter() {
            let inside = x0 <= px - COL_R && px + COL_R <= x1 && y0 <= qy - COL_R && qy + COL_R <= y1;
            let g = if o.kind == Kind::Room && inside {
                py::min_from(px - COL_R - x0, [x1 - px - COL_R, qy - COL_R - y0, y1 - qy - COL_R])
            } else {
                point_rect_dist(&o.rect, px, qy) - COL_R
            };
            gaps.push(Gap {
                g,
                level: o.level.as_str(),
                name: o.name.clone(),
                to: format!("column {}", column_name(px, qy)),
            });
        }
        let g = Float(min_f(arms.iter().map(|arm| rect_gap(&o.rect, arm))));
        gaps.push(Gap {
            g,
            level: o.level.as_str(),
            name: o.name.clone(),
            to: "centre column B2".to_owned(),
        });
    }
    for s in reg.sectors.iter().filter(|s| s.kind != Kind::Solid) {
        for &[px, qy] in COLS.iter() {
            gaps.push(Gap {
                g: Float(sector_dist(px, qy, &s.sector)) - COL_R,
                level: s.level.as_str(),
                name: s.name.clone(),
                to: format!("column {}", column_name(px, qy)),
            });
        }
        let g = Float(min_f(arms.iter().map(|arm| sector_rect_gap(&s.sector, arm))));
        gaps.push(Gap {
            g,
            level: s.level.as_str(),
            name: s.name.clone(),
            to: "centre column B2".to_owned(),
        });
    }
    gaps
}

/// Every lower furniture piece's gap to each of ECLIPSE's column drink rings.
fn ring_gaps(reg: &Registry) -> Vec<Gap> {
    let ring = |name: &str, g: Num, px: Num, qy: Num| Gap {
        g,
        level: Level::Lower.as_str(),
        name: name.to_owned(),
        to: format!("ring {}", column_name(px, qy)),
    };
    let mut rings = Vec::new();
    for o in reg
        .obst
        .iter()
        .filter(|o| o.level == Level::Lower && o.kind == Kind::Item)
    {
        for &[px, qy] in CLUB_COL_RINGS.iter() {
            rings.push(ring(
                &o.name,
                point_rect_dist(&o.rect, px, qy) - *CLUB_COL_RING_R,
                px,
                qy,
            ));
        }
    }
    for s in reg
        .sectors
        .iter()
        .filter(|s| s.level == Level::Lower && s.kind == Kind::Item)
    {
        for &[px, qy] in CLUB_COL_RINGS.iter() {
            rings.push(ring(
                &s.name,
                Float(sector_dist(px, qy, &s.sector)) - *CLUB_COL_RING_R,
                px,
                qy,
            ));
        }
    }
    rings
}

/// The least `rect_gap` between a rect of `a` and a rect of `b`, as a number.
fn nearest(a: &[[Num; 4]], b: &[[Num; 4]]) -> Num {
    Float(min_f(a.iter().flat_map(|x| b.iter().map(move |y| rect_gap(x, y)))))
}

/// The named walking-width rows `(label, gap, need)`: the lanes and aisles round the core, the kitchen, the bar and
/// ECLIPSE.
fn walk_rows() -> Vec<(&'static str, Num, Num)> {
    let (p, a) = (CLEAR_PRIMARY, CLEAR_AISLE);
    let b = CROSS_SPAN / 2;
    let sr = STAND_TOP / 2 + STAND_REACH;
    let west_cubes = max_num(channel_cubes(&CHANNELS[0]).iter().map(|c| c[2]));
    let east_cubes = min_num(channel_cubes(&CHANNELS[1]).iter().map(|c| c[0]));
    // the service bar and its stools, as registered
    let stools = [
        SERVICE_BAR[0],
        SERVICE_BAR[1],
        *SERVICE_FRONT + BAR_STOOL_SET + STOOL_HALF,
        SERVICE_BAR[3],
    ];
    let pit_boxes: Vec<[Num; 4]> = PIT_LEDGES
        .iter()
        .map(|seg| ledge_box(seg[0], seg[1], seg[2], seg[3], pit_ledge_face(seg)))
        .collect();
    let wall_boxes: Vec<[Num; 4]> = CLUB_WALL_LEDGES
        .iter()
        .map(|l| ledge_box(l[0], l[1], l[2], l[3], l[4]))
        .collect();
    let standing: Vec<[Num; 4]> = CLUB_STANDING_TOPS.iter().map(|&t| standing_box(t)).collect();
    let tops: Vec<[Num; 4]> = CLUB_HIGHTOPS
        .iter()
        .map(hightop_box)
        .chain(standing.iter().copied())
        .collect();
    let r = CLUB_COCKTAIL_R;
    let cocktails: Vec<[Num; 4]> = CLUB_BANQUETTE_TABLES
        .iter()
        .flatten()
        .map(|&[x, y]| [x - r, y - r, x + r, y + r])
        .collect();
    let sofas: Vec<[Num; 4]> = CLUB_SOFAS.iter().map(|s| [s[0], s[1], s[2], s[3]]).collect();
    let gap_x = (CLUB_SOFA_GROUPS[0][0] + CLUB_SOFA_GROUPS[1][0]) / 2;
    let standing_apart = min_f(
        standing
            .iter()
            .flat_map(|x| standing.iter().filter(move |y| *x != **y).map(move |y| rect_gap(x, y))),
    );
    let sofa_opening = min_f(sofas.iter().flat_map(|x| {
        sofas
            .iter()
            .filter(move |y| x[0] < gap_x && gap_x < y[0])
            .map(move |y| rect_gap(x, y))
    }));
    let booths = *VIP_BOOTH_Y + BOOTH;
    vec![
        ("core ↔ centre column", CROSS[0] - b - CORE[2], p),
        ("west channel cubes ↔ stair void", VOID[0] - west_cubes, p),
        ("stair void ↔ east channel cubes", east_cubes - VOID[2], p),
        ("core door ↔ stair void (landing)", CORE[1] - VOID[3], p),
        ("kitchen ↔ core (service lift)", CORE[0] - KITCHEN[2], a),
        ("west channel cubes ↔ standing tables", STAND_X[0] - sr - west_cubes, p),
        ("standing tables ↔ east channel cubes", east_cubes - STAND_X[1] - sr, p),
        ("standing tables (axis lane)", STAND_X[1] - STAND_X[0] - 2 * sr, p),
        (
            "standing tables ↔ stair void",
            VOID[1] - max_num(STAND_Y.iter().copied()) - sr,
            p,
        ),
        ("kitchen west aisle", KITCHEN_ISLAND[0] - KITCHEN_WEST[2], a),
        ("kitchen east aisle", KITCHEN[2] - ROOM_WALL - KITCHEN_ISLAND[2], a),
        ("kitchen: butcher display ↔ island", KITCHEN_ISLAND[1] - BUTCHER[3], a),
        ("kitchen: island ↔ pass", KITCHEN_PASS[1] - KITCHEN_ISLAND[3], a),
        ("centre column ↔ portal glass", INT_X - (CROSS[0] + b), a),
        ("glass bar ↔ west private rooms", BAR_GLASS[0] - WEST_ROOM_X, a),
        ("stair void ↔ bar glass (walkway)", VOID[1] - BAR_GLASS[3], p),
        ("bar door ↔ bar stools (inside)", BAR_GLASS[3] - BAR_STOOLS_Y, p),
        ("club inner door ↔ dance pit", DANCE[0] - VESTIBULE[2], p),
        ("dance floor ↔ DJ booth", DJ_CLUB[0] - DANCE[2], a),
        ("VIP rail ↔ dance pit", DANCE[1] - VIP_RAIL_Y - VIP_RAIL_T, a),
        ("service bar stools ↔ dance pit", DANCE[0] - stools[2], p),
        ("club inner door ↔ pit ledges", nearest(&[*VESTIBULE], &pit_boxes), p),
        ("service bar stools ↔ pit ledges", nearest(&[stools], &pit_boxes), p),
        ("service bar stools ↔ high-tops", nearest(&[stools], &tops), p),
        ("high-tops ↔ pit ledges", nearest(&tops, &pit_boxes), a),
        ("high-tops ↔ wall ledges", nearest(&tops, &wall_boxes), a),
        ("banquette tables ↔ high-tops", nearest(&cocktails, &tops), a),
        ("standing tops apart", Float(standing_apart), a),
        ("high-tops ↔ sunken lounge sofas", nearest(&tops, &sofas), a),
        ("sunken lounge: step opening", Float(sofa_opening), a),
        ("service bar end ↔ sunken lounge", nearest(&[stools], &sofas), a),
        ("alcove table ↔ service bar", nearest(&cocktails, &[stools]), a),
        ("VIP rail stools ↔ booths", *VIP_RAIL_STOOL_Y - STOOL_HALF - booths, a),
        ("host stand ↔ VIP gap (opening left)", VIP_HOST_STAND[0] - VIP_GAP[0], a),
        ("VIP dance inlay ↔ booths", CLUB_VIP_DANCE[1] - booths, a),
        (
            "VIP dance inlay ↔ rail stools",
            *VIP_RAIL_STOOL_Y - STOOL_HALF - CLUB_VIP_DANCE[3],
            a,
        ),
        (
            "VIP rail (west) ↔ dance inlay (way to the restroom door)",
            CLUB_VIP_DANCE[0] - VIP_LEDGE[0],
            a,
        ),
        ("VIP dance inlay ↔ VIP rail (east)", VIP_LEDGE[2] - CLUB_VIP_DANCE[2], a),
    ]
}

/// The line a column or ring gap prints, `kind` its leading word.
fn gap_line(kind: &str, gp: &Gap) -> String {
    format!(
        "  {kind} {}  {}  {} ↔ {}",
        fixed_width(gp.g, 5, 1),
        pad(gp.level, LEVEL_WIDTH),
        gp.name,
        gp.to
    )
}

/// render_plan.py:3887 `_clearance_orig`, the original `clearance_report`: column clearance, the drink rings and the named rows.
fn column_report(reg: &Registry, out: &mut impl Write) -> io::Result<()> {
    let gaps = column_gaps(reg);
    let rings = ring_gaps(reg);
    let walk = walk_rows();
    let bad: Vec<&Gap> = gaps.iter().filter(|gp| gp.g < CLEAR_COLUMN - TOLERANCE).collect();
    writeln!(
        out,
        "column clearance (min {CLEAR_COLUMN}): {} pairs checked, {} below minimum",
        gaps.len(),
        bad.len()
    )?;
    let mut sorted: Vec<&Gap> = gaps.iter().collect();
    sorted.sort_by(|a, b| cmp_gap(a, b));
    for gp in sorted.into_iter().take(TIGHTEST_COLUMNS) {
        writeln!(out, "{}", gap_line("tightest ", gp))?;
    }
    for gp in bad {
        writeln!(out, "{}", gap_line("VIOLATION", gp))?;
    }
    let bad_rings: Vec<&Gap> = rings.iter().filter(|gp| gp.g < CLEAR_AISLE - TOLERANCE).collect();
    writeln!(
        out,
        "column drink rings (min {CLEAR_AISLE}): {} pairs checked, {} below minimum",
        rings.len(),
        bad_rings.len()
    )?;
    let mut sorted: Vec<&Gap> = rings.iter().collect();
    sorted.sort_by(|a, b| cmp_gap(a, b));
    for gp in sorted.into_iter().take(TIGHTEST_RINGS) {
        writeln!(out, "{}", gap_line("tightest ", gp))?;
    }
    for gp in bad_rings {
        writeln!(out, "{}", gap_line("VIOLATION", gp))?;
    }
    for (label, g, need) in walk {
        writeln!(
            out,
            "  {} {} (need {})  {label}",
            verdict(g >= need),
            fixed_width(g, 5, 1),
            width(need, 2)
        )?;
    }
    Ok(())
}

/// The restroom block's rect on a level.
fn block(level: Level) -> [Num; 4] {
    if level == Level::Main {
        *RR_BLOCK_MAIN
    } else {
        *RR_BLOCK_LOWER
    }
}

/// render_plan.py:4230's restroom lines: each level's block and rooms, the block's three lane rows and the lobby's
/// bench gap.
fn restroom_report(out: &mut impl Write) -> io::Result<()> {
    writeln!(out, "restrooms:")?;
    for level in [Level::Main, Level::Lower] {
        let b = block(level);
        writeln!(
            out,
            "  {} block x {}-{}, y {}-{} ({} x {})",
            pad(level.as_str(), LEVEL_WIDTH),
            b[0],
            b[2],
            b[1],
            b[3],
            fixed(b[2] - b[0], 1),
            fixed(b[3] - b[1], 1)
        )?;
        for (name, room, door) in rr_rooms(level) {
            let fit = rr_fit(&room, &door);
            let [rx0, ry0, rx1, ry1] = room;
            let st: Vec<String> = fit
                .stalls
                .iter()
                .map(|s| format!("{}x{}", fixed(s[2] - s[0], 2), fixed(s[3] - s[1], 2)))
                .collect();
            let vl = fit.vanity[3] - fit.vanity[1];
            writeln!(
                out,
                "  {} {} {name}: room {} x {}, aisle {} (need {CLEAR_AISLE}), door {} at y {}-{}, {} stalls {}, vanity {} long ({} basins)",
                verdict(fit.aisle_width >= CLEAR_AISLE - TOLERANCE),
                pad(level.as_str(), LEVEL_WIDTH),
                fixed(rx1 - rx0, 2),
                fixed(ry1 - ry0, 2),
                fixed(fit.aisle_width, 2),
                fixed(door[1] - door[0], 0),
                door[0],
                door[1],
                fit.stalls.len(),
                st.join("  "),
                fixed(vl, 1),
                py::max(1, py::int(vl.floordiv(RR_BASIN_PITCH)))
            )?;
        }
    }
    let b = *RR_BLOCK_MAIN;
    let cubes = CHANNEL_CUBES[0][0];
    let rows = [
        (
            "restroom block ↔ west channel cubes (lane)",
            cubes - b[2],
            CLEAR_PRIMARY,
        ),
        ("restroom block ↔ column A2", RING[1] - COL_R - b[3], CLEAR_COLUMN),
        (
            "restroom block ↔ nearest lounge piece",
            b[1] - (LOUNGE_TREE[1] + LOUNGE_PLINTH / 2),
            CLEAR_AISLE,
        ),
    ];
    for (label, gap, need) in rows {
        writeln!(
            out,
            "  {} {} {} (need {})  {label}",
            verdict(gap >= need - TOLERANCE),
            pad(Level::Main.as_str(), LEVEL_WIDTH),
            fixed_width(gap, 5, 2),
            width(need, 2)
        )?;
    }
    for level in [Level::Main, Level::Lower] {
        let benches: Vec<[Num; 4]> = lobby_pieces(level)
            .into_iter()
            .filter(|(n, _, _)| *n == BENCH)
            .map(|(_, r, _)| r)
            .collect();
        let gap = benches[1][0] - benches[0][2];
        writeln!(
            out,
            "  {} {} {} (need {CLEAR_PRIMARY})  lift lobby between the benches",
            verdict(gap >= CLEAR_PRIMARY - TOLERANCE),
            pad(level.as_str(), LEVEL_WIDTH),
            fixed_width(gap, 5, 2)
        )?;
    }
    Ok(())
}

/// render_plan.py:4262 `_vitrine_report`: the main lobby's vitrine off the north door's jamb, out of the core door's
/// span, and its prompt (the open face's middle) at least a call prompt's reach (`kit.call_distance`) from both
/// banks' call panels.
fn vitrine_report(kit: &Kit, out: &mut impl Write) -> io::Result<()> {
    let r = lobby_pieces(Level::Main)
        .into_iter()
        .find(|(n, _, _)| *n == VITRINE)
        .map(|(_, r, _)| r)
        .unwrap_or_else(|| panic!("IndexError: no {VITRINE} on the main lobby"));
    let (west, _) = lift_shafts();
    let jamb = (LIFT_SIZE - LIFT_DOOR) / 2;
    let panel_y = (west[0][3] - jamb + west[1][1] + jamb) / 2;
    let prompt = [r[0], (r[1] + r[3]) / 2];
    let calls = [LOBBY[0], LOBBY[2]].map(|x| py::dist((prompt[0], prompt[1]), (x, panel_y)));
    let north = &west[west.len() - 1];
    let rows = [
        (
            r[1] - (north[1] + jamb + LIFT_DOOR),
            Int(0),
            "lobby vitrine off the north lift door's jamb".to_owned(),
        ),
        (
            r[0] - CORE_DOOR[1],
            Int(0),
            "lobby vitrine east of the core door's span (the middle walking line)".to_owned(),
        ),
        (
            Float(min_f(calls)),
            kit.call_distance,
            format!(
                "lobby vitrine's prompt {} to the nearest call panel (y {panel_y})",
                tuple_repr(&prompt)
            ),
        ),
    ];
    writeln!(
        out,
        "  lobby vitrine (main): x {}-{}, y {}-{} ({} x {}), shopper's spot {}",
        r[0],
        r[2],
        r[1],
        r[3],
        fixed(r[2] - r[0], 1),
        fixed(r[3] - r[1], 1),
        tuple_repr(&lobby_vitrine_spot(&r))
    )?;
    for (gap, need, label) in rows {
        writeln!(
            out,
            "  {} main  {} (need {})  {label}",
            verdict(gap >= need - TOLERANCE && gap > 0),
            fixed_width(gap, 5, 2),
            general(need)
        )?;
    }
    Ok(())
}

/// render_plan.py:4230 `clearance_report`, the 5c3 wrapper `__main__` calls: the original's lines, the restroom pairs,
/// then the vitrine.
///
/// # Errors
/// When `out` fails.
pub fn clearance_report(reg: &Registry, kit: &Kit, out: &mut impl Write) -> io::Result<()> {
    column_report(reg, out)?;
    restroom_report(out)?;
    vitrine_report(kit, out)
}
