//! The garden detail's constants that have their home in the Sky Garden's plan (`studio/context/skygarden_plan.py`),
//! in Plan or in Kit, held to those homes: each Rust constant that cites one equals it (or the stated multiple of it),
//! so a change there fails here.
//!
//! Run: `cargo test -p seoul-facades --test garden_constants` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use pysource::PySource;
use seoul_facades::game::garden_fit::{fittings, pavilion, plants, stone};
use seoul_facades::game::park::{jeongja, stones};
use seoul_facades::game::planting::stems;
use support::{kit, plan, repo};

/// The Sky Garden's plan.
const GARDEN_PLAN: &str = "studio/context/skygarden_plan.py";
/// Values computed two ways agree this closely.
const CLOSE: f64 = 1e-9;

fn garden() -> PySource {
    PySource::load(&repo(), GARDEN_PLAN).unwrap()
}

/// The text of `name`'s assigned expression.
fn text(name: &str) -> String {
    garden().expr(name).unwrap()
}

/// `name`'s number (a plain assignment or one of a tuple's targets).
fn number(name: &str) -> f64 {
    garden().number(name, &[]).unwrap()
}

/// The numbers written after `key` in `text`, up to the end of its value: one number, or a list's (nested lists
/// flattened).
fn after(text: &str, key: &str) -> Vec<f64> {
    let from = text.find(key).unwrap_or_else(|| panic!("no {key} in {text}")) + key.len();
    let rest = &text[from..];
    let end = if rest.trim_start().starts_with('[') {
        // The matching close of the list.
        let mut depth = 0;
        rest.char_indices()
            .find_map(|(i, c)| {
                depth += i32::from(c == '[') - i32::from(c == ']');
                (c == ']' && depth == 0).then_some(i + 1)
            })
            .unwrap()
    } else {
        rest.find([',', ')']).unwrap_or(rest.len())
    };
    rest[..end]
        .split(|c: char| !(c.is_ascii_digit() || c == '.' || c == '-'))
        .filter(|t| !t.is_empty())
        .map(|t| t.parse().unwrap())
        .collect()
}

/// The one number after `key` in `name`'s text.
fn at(name: &str, key: &str) -> f64 {
    let all = after(&text(name), key);
    assert_eq!(all.len(), 1, "{name} {key}");
    all[0]
}

fn same(got: f64, want: f64, what: &str) {
    assert!((got - want).abs() < CLOSE, "{what}: {got} is not the home's {want}");
}

#[test]
fn the_jeongjas_values_are_the_sky_gardens() {
    assert_eq!(after(&text("ROOF_RUN"), ""), jeongja::ROOF_RUN);
    assert_eq!(after(&text("ROOF_PITCH"), ""), jeongja::ROOF_PITCH);
    same(jeongja::GIWA_W, at("ROOF", "giwa_w="), "GIWA_W");
    same(jeongja::GIWA_PITCH, 2.0 * at("ROOF", "giwa_pitch="), "GIWA_PITCH");
    same(jeongja::HIP_W, at("ROOF", "hip_w="), "HIP_W");
    // The finial's lengths, each a radius and a height.
    let finial = after(&text("ROOF"), "finial=");
    same(jeongja::FINIAL_TAPER, finial[2] / finial[0], "FINIAL_TAPER");
    same(jeongja::FINIAL_FOOT, finial[1] / (finial[1] + finial[3]), "FINIAL_FOOT");
    assert_eq!(pavilion::LINTEL, [at("BEAMS", "(w="), at("BEAMS", " h=")]);
    let bracket = after(&text("BEAMS"), "bracket=");
    assert_eq!(pavilion::BRACKET, [bracket[0], at("BEAMS", "h2="), bracket[1]]);
    assert_eq!(
        pavilion::RAIL_TOPS,
        [at("RAILING", "top="), at("RAILING", "mid="), at("RAILING", "low=")]
    );
    same(pavilion::RAIL_W, at("RAILING", " w="), "RAIL_W");
    same(pavilion::BALUSTER_W, at("RAILING", "baluster="), "BALUSTER_W");
    same(
        pavilion::BALUSTER_PITCH,
        1.5 * at("RAILING", "pitch="),
        "BALUSTER_PITCH",
    );
    same(pavilion::ENTRY, at("RAILING", "entry="), "ENTRY");
    same(pavilion::LANTERN_W, at("LANTERN", "(w="), "LANTERN_W");
    same(pavilion::LANTERN_H, at("LANTERN", " h="), "LANTERN_H");
    same(pavilion::LANTERN_CAP, at("LANTERN", "cap="), "LANTERN_CAP");
    same(pavilion::LANTERN_DROP, at("LANTERN", "drop="), "LANTERN_DROP");
    same(pavilion::LANTERN_INSET, at("LANTERN", "inset="), "LANTERN_INSET");
    // The cushion is the house's, by name in the garden plan.
    let cushion = text("CUSHION");
    assert!(
        cushion.contains("s=P[\"FLOOR_CUSHION\"]") && cushion.contains("h=P[\"FLOOR_CUSHION_H\"]"),
        "{cushion}"
    );
    assert_eq!(
        pavilion::CUSHION,
        [plan(&["FLOOR_CUSHION"]), plan(&["FLOOR_CUSHION_H"])]
    );
    same(pavilion::CUSHION_GAP, at("CUSHION", "gap="), "CUSHION_GAP");
}

#[test]
fn the_decks_and_the_stairs_values_are_the_sky_gardens() {
    assert_eq!(fittings::SCOPE_BASE, [at("SCOPE", "base="), at("SCOPE", "base_t=")]);
    assert_eq!(fittings::SCOPE_YOKE[..], after(&text("SCOPE"), "yoke=")[..]);
    let ring = at("SCOPE", "ring_r=") / at("SCOPE", "tube_r=");
    assert!(
        (fittings::SCOPE_RING[0] - ring).abs() < 0.005,
        "SCOPE_RING to two places"
    );
    same(fittings::SCOPE_RING[1], at("SCOPE", "ring_l="), "SCOPE_RING length");
    assert_eq!(
        fittings::SCOPE_EYE,
        [2.0 * at("SCOPE", "eye_r="), at("SCOPE", "eye_l=")]
    );
    same(fittings::PLATE_SET, number("PLATE_SET"), "PLATE_SET");
    same(fittings::PLATE_W, at("PLATE_PANEL", "(w="), "PLATE_W");
    same(fittings::PLATE_H, at("PLATE_PANEL", " h="), "PLATE_H");
    same(fittings::PLATE_TOP, at("PLATE_PANEL", "top="), "PLATE_TOP");
    same(fittings::PLATE_TILT, at("PLATE_PANEL", "tilt="), "PLATE_TILT");
    same(fittings::PLATE_POST, at("PLATE_PANEL", "post="), "PLATE_POST");
    assert_eq!(
        fittings::STEP_LIGHT[..2],
        [at("STEP_LIGHT", "(w="), at("STEP_LIGHT", " h=")]
    );
    same(
        fittings::NOSING[0],
        kit().number(&["Detail", "BRASS_LINE"]).unwrap(),
        "NOSING",
    );
    same(stone::DECK_BOARD, number("DECK_BOARD"), "DECK_BOARD");
}

#[test]
fn the_plantings_and_the_stones_values_are_the_sky_gardens() {
    same(stems::CULM_LEAN, at("BAMBOO", "lean="), "CULM_LEAN");
    same(plants::NODE_PITCH, 2.0 * at("BAMBOO", "node="), "NODE_PITCH");
    same(plants::NODE_R, at("BAMBOO", "node_r="), "NODE_R");
    let seed = number("SEED");
    same(f64::from(stems::CULM_SEED), seed, "CULM_SEED");
    same(f64::from(plants::SHRUB_SEED), seed, "SHRUB_SEED");
    same(stones::STONE_TURN, 2.0 * number("STONE_YAW"), "STONE_TURN");
}
