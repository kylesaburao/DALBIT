//! render_plan.py:574 `extras_report`: the 5c3 extras' measured clearances. Each named piece's nearest registered
//! neighbour on the main floor (the script has no furniture-to-furniture check), then the named pairs that bind them.
//!
//! The Python guards each pair with `"NAME" in globals()`. Every name but `PANTRY_RACK` is defined, so those pairs
//! always print and the pantry rack's pair, which render_plan.py never defines the rack for, never does.

use std::io::{self, Write};

use super::gap::{max_num, min_f, rect_gap, verdict};
use crate::consts::{
    CART_RECT, CHANNEL_CUBE_INSET, CHANNELS, CLEAR_AISLE, CLEAR_PRIMARY, CORE, CORE_DOOR, CROSS, CROSS_ARM, CROSS_SPAN,
    GAME_REACH, GAME_TABLE, HALL_PLANTERS, KITCHEN, LEAN_RAILS, PEDESTAL_W, TELESCOPES, VOID, WAIT_LOUNGE, WINE_WALL,
};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed_width, pad, width};
use crate::registry::{Kind, Level, Obst, Registry};

/// The pieces whose nearest neighbour prints, in the Python's tuple (`mine`).
const MINE: [&str; 13] = [
    "meat display fridge",
    "waiting lounge",
    "coffee bar",
    "wine wall",
    "hall planter",
    "vase plinth",
    "channel lantern",
    "kitchen pantry rack",
    "patio heater",
    "lawn game table",
    "lean rail",
    "telescope",
    "drinks cart",
];
/// The first line.
const HEADER: &str =
    "extras: nearest free-standing neighbour (walls, glass, water and the core with its contents left out)";
/// A piece's name column's width (`{name:22}`).
const NAME_WIDTH: usize = 22;
/// The name the nearest-neighbour search leaves out with the solids: the core.
const CORE_NAME: &str = "core";
/// The target the stair-top pairs measure to.
const STAIR_TOP: &str = "stair top";
/// The target the host-desk pairs measure to.
const HOST_DESK: &str = "host desk";
/// Python's tolerance under a need (`need - 1e-6`).
const TOLERANCE: f64 = 1e-6;

/// Whether a rect lies wholly inside the core.
fn inside_core(r: &[Num; 4]) -> bool {
    CORE[0] <= r[0] && r[2] <= CORE[2] && CORE[1] <= r[1] && r[3] <= CORE[3]
}

/// `min(((gap, name), ...), default=(0, "-"))` over `(gap, name)` tuples: the least gap, then the least name, the
/// first of equals.
fn nearest_neighbour<'a>(pairs: impl Iterator<Item = (f64, &'a str)>) -> (Num, &'a str) {
    let mut best: Option<(f64, &str)> = None;
    for cand in pairs {
        if best.is_none_or(|b| cand.0 < b.0 || (cand.0 == b.0 && cand.1 < b.1)) {
            best = Some(cand);
        }
    }
    best.map_or((Int(0), "-"), |(g, n)| (Float(g), n))
}

/// The point-to-rect distance `math.hypot(max(0, x0 - x, x - x1), max(0, y0 - y, y - y1))` to the nearest of the rects
/// whose names are among `names`.
///
/// # Panics
/// When no piece has such a name, as `min()` of nothing raises.
fn pt_gap(items: &[&Obst], pt: [Num; 2], names: &[&str]) -> Num {
    Float(min_f(items.iter().filter(|q| names.contains(&q.name.as_str())).map(
        |q| {
            let [x0, y0, x1, y1] = q.rect;
            py::hypot(
                py::max_from(Int(0), [x0 - pt[0], pt[0] - x1]),
                py::max_from(Int(0), [y0 - pt[1], pt[1] - y1]),
            )
        },
    )))
}

/// The first point of the last main-floor target with this name (`{t[1]: t[2][0] ...}[name]`).
///
/// # Panics
/// When no main-floor target has the name, as the dict lookup raises `KeyError`.
fn target_point(reg: &Registry, name: &str) -> [Num; 2] {
    reg.targets
        .iter()
        .rev()
        .find(|t| t.level == Level::Main && t.name == name)
        .map(|t| t.points[0])
        .unwrap_or_else(|| panic!("KeyError: {name:?}"))
}

/// The pairs `(label, gap, need)` that bind the extras.
fn pairs(reg: &Registry, items: &[&Obst]) -> Vec<(&'static str, Num, Num)> {
    let (p, a) = (CLEAR_PRIMARY, CLEAR_AISLE);
    let rects_named =
        |name: &str| -> Vec<[Num; 4]> { items.iter().filter(|q| q.name == name).map(|q| q.rect).collect() };
    let waiting_lounge_second = if WAIT_LOUNGE[2] == CORE[0] {
        (
            "waiting lounge ↔ kitchen (passage mouth)",
            KITCHEN[1] - WAIT_LOUNGE[3],
            a,
        )
    } else {
        ("waiting lounge ↔ core door jamb", CORE_DOOR[0] - WAIT_LOUNGE[2], Int(0))
    };
    let mut pairs = vec![
        (
            "waiting lounge ↔ stair-top target",
            pt_gap(items, target_point(reg, STAIR_TOP), &["waiting lounge"]),
            p / 2,
        ),
        waiting_lounge_second,
        (
            "meat fridge ↔ host-desk target",
            pt_gap(items, target_point(reg, HOST_DESK), &["meat display fridge"]),
            p / 2,
        ),
        (
            "coffee bar ↔ stair-top target",
            pt_gap(items, target_point(reg, STAIR_TOP), &["coffee bar"]),
            p / 2,
        ),
    ];
    // every piece east of the wine wall in its band, raised floors included: whatever the core-side layout is
    let east: Vec<[Num; 4]> = items
        .iter()
        .filter(|q| {
            q.kind != Kind::Solid && q.rect[0] >= WINE_WALL[2] && q.rect[1] < WINE_WALL[3] && q.rect[3] > WINE_WALL[1]
        })
        .map(|q| q.rect)
        .collect();
    if !east.is_empty() {
        pairs.push((
            "wine wall ↔ nearest piece east (route north)",
            Float(min_f(east.iter().map(|t| rect_gap(&WINE_WALL, t)))),
            p,
        ));
    }
    pairs.push((
        "hall planters ↔ stair-top target",
        pt_gap(items, target_point(reg, STAIR_TOP), &["hall planter"]),
        p / 2,
    ));
    let cubes = (
        VOID[0] - (CHANNELS[0][2] - CHANNEL_CUBE_INSET),
        CHANNELS[1][0] + CHANNEL_CUBE_INSET - VOID[2],
    );
    pairs.push((
        "west head planter ↔ stair void (as the cube rows)",
        VOID[0] - HALL_PLANTERS[0][2],
        py::round_to(cubes.0, 2),
    ));
    pairs.push((
        "stair void ↔ east head planter (as the cube rows)",
        HALL_PLANTERS[1][0] - VOID[2],
        py::round_to(cubes.1, 2),
    ));
    pairs.push((
        "vase plinths ↔ host-desk target",
        pt_gap(items, target_point(reg, HOST_DESK), &["vase plinth"]),
        p / 2,
    ));
    let (arm_a, arm_b) = (*CROSS_ARM / 2, CROSS_SPAN / 2);
    let arm = [CROSS[0] - arm_a, CROSS[1] - arm_b, CROSS[0] + arm_a, CROSS[1] + arm_b];
    pairs.push((
        "east head planter ↔ centre column's south arm (way to the portal)",
        Float(rect_gap(&HALL_PLANTERS[1], &arm)),
        p,
    ));
    let cabanas = rects_named("cabana");
    let [gx, gy] = *GAME_TABLE;
    let reach = *GAME_REACH;
    let gr = [gx - reach, gy - reach, gx + reach, gy + reach];
    let chairs_west: Vec<Num> = items
        .iter()
        .filter(|q| q.name == "terrace grill" && q.rect[2] <= gr[0])
        .map(|q| q.rect[2])
        .collect();
    let loungers = rects_named("loungers");
    let half = PEDESTAL_W / 2;
    let telescopes: Vec<[Num; 4]> = TELESCOPES
        .iter()
        .map(|&[x, y]| [x - half, y - half, x + half, y + half])
        .collect();
    if !cabanas.is_empty() {
        pairs.push((
            "game table ↔ cabanas",
            Float(min_f(cabanas.iter().map(|c| rect_gap(&gr, c)))),
            a,
        ));
    }
    if !chairs_west.is_empty() {
        pairs.push((
            "game table ↔ terrace chairs (lawn lane)",
            gr[0] - max_num(chairs_west),
            a,
        ));
    }
    if !loungers.is_empty() {
        pairs.push((
            "telescopes ↔ loungers",
            Float(min_f(
                telescopes
                    .iter()
                    .flat_map(|t| loungers.iter().map(move |q| rect_gap(t, q))),
            )),
            a,
        ));
        pairs.push((
            "loungers ↔ lean rail",
            Float(min_f(
                LEAN_RAILS
                    .iter()
                    .flat_map(|r| loungers.iter().map(move |q| rect_gap(r, q))),
            )),
            a,
        ));
    }
    let cart_gap = |names: &[&str]| -> Num {
        Float(min_f(
            items
                .iter()
                .filter(|q| names.contains(&q.name.as_str()))
                .map(|q| rect_gap(&CART_RECT, &q.rect)),
        ))
    };
    pairs.push(("drinks cart ↔ bench", cart_gap(&["bench"]), a));
    pairs.push(("drinks cart ↔ planters", cart_gap(&["planter"]), Int(0)));
    pairs.push(("drinks cart ↔ cabana", cart_gap(&["cabana"]), a));
    pairs.push(("drinks cart ↔ loungers", cart_gap(&["loungers"]), a));
    pairs
}

/// render_plan.py:574 `extras_report`.
///
/// # Errors
/// When `out` fails.
///
/// # Panics
/// Where the Python raises: a missing `stair top` or `host desk` target, or a named piece the pairs measure to
/// that is not registered.
pub fn extras_report(reg: &Registry, out: &mut impl Write) -> io::Result<()> {
    let items: Vec<&Obst> = reg.obst.iter().filter(|o| o.level == Level::Main).collect();
    writeln!(out, "{HEADER}")?;
    let mut seen: Vec<&str> = Vec::new();
    for o in &items {
        if !MINE.contains(&o.name.as_str()) || seen.contains(&o.name.as_str()) {
            continue;
        }
        let same: Vec<&&Obst> = items.iter().filter(|p| p.name == o.name).collect();
        let (gap, to) = nearest_neighbour(same.iter().flat_map(|p| {
            items
                .iter()
                .filter(|q| q.name != o.name && q.kind != Kind::Solid && q.name != CORE_NAME && !inside_core(&q.rect))
                .map(move |q| (rect_gap(&p.rect, &q.rect), q.name.as_str()))
        }));
        seen.push(o.name.as_str());
        writeln!(
            out,
            "  {} {}  to {to}",
            pad(&o.name, NAME_WIDTH),
            fixed_width(gap, 5, 1)
        )?;
    }
    for (label, g, need) in pairs(reg, &items) {
        writeln!(
            out,
            "  {} {} (need {})  {label}",
            verdict(g >= need - TOLERANCE),
            fixed_width(g, 5, 1),
            width(need, 2)
        )?;
    }
    Ok(())
}
