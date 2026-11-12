//! The sampler's checks past the pieces: each export's site, collar bay and fin foot against the harness's run of the
//! spec, and the harness's lit-room grids (`rooms.json`) against the study's own (`lit.json`), cell for cell.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use serde_json::{Value, json};

use super::super::support::{meta, rooms, sites};

/// The study's lit-room grids, from its `#export` view.
pub const LIT_FILE: &str = "lit.json";
/// The harness's collar bays in `groups.json`, by tower.
pub const BAYS: &str = "collarBay";
/// The harness's collar seats in `groups.json`, by tower.
pub const SEATS: &str = "collarSeat";
/// The export's collar seat fields, each the harness's `T.collarSeat` field of the same name (`towerJSON`).
const SEAT_FIELDS: [&str; 9] = [
    "face",
    "passage",
    "jamb",
    "seam",
    "glass",
    "doors",
    "doorsPlan",
    "door",
    "casings",
];
/// The harness's fin feet in `groups.json`, by tower.
pub const FIN_FOOT: &str = "finFoot";
/// The harness's copy of the spec's data blocks (`SITES` and `STADIUM`, with the spec's sha256).
pub const SPEC_DATA_FILE: &str = "spec-data.json";
/// `spec-data.json`'s sites.
pub const SPEC_DATA_SITES: &str = "SITES";

/// The export's collar bay fields, each with the harness's `stadiumBay` fields it holds in order (`facade-3d.html`'s
/// `towerJSON`).
const BAY_FIELDS: [(&str, &[&str]); 6] = [
    ("edge", &["i"]),
    ("bays", &["n"]),
    ("envelope", &["h0", "h1"]),
    ("returns", &["ur0", "ur1"]),
    ("junction", &["r0", "r1"]),
    ("piers", &["j0", "ja", "jb", "j1"]),
];

/// `lit.json`'s fields: the cell count a side, the grids, and per grid its key, tones and per-row strings (a row's
/// character per cell: `.` dark, else the tone index; and `.` dark, else the blind's pixels, `0` for none).
const CELLS: &str = "cells";
const GRIDS: &str = "grids";
const BASE: &str = "base";
const SPAN: &str = "span";
const TONE: &str = "tone";
const BLIND: &str = "blind";
const DARK: char = '.';
/// The radix of `lit.json`'s tone and blind digits.
const RADIX: u32 = 10;

/// `key`'s export meta against the harness: its site against the spec's `SITES`, its collar bay and collar seat against
/// the ones the harness's build kept, and its fin foot.
pub fn check_meta(key: &str, m: &Value, groups: &Value, spec_sites: &Value) {
    let site = &spec_sites[key];
    assert_eq!(m[meta::SITE][meta::CENTRE], site[sites::CENTRE], "{key}: site centre");
    assert_eq!(m[meta::SITE][meta::YAW_DEGREES], site[sites::YAW], "{key}: site yaw");
    let bay = &groups[BAYS][key];
    for (field, from) in BAY_FIELDS {
        let want = match from {
            [one] => bay[*one].clone(),
            many => Value::Array(many.iter().map(|k| bay[*k].clone()).collect()),
        };
        assert_eq!(m[meta::COLLAR_BAY][field], want, "{key}: collarBay.{field}");
    }
    for field in SEAT_FIELDS {
        assert_eq!(
            m[meta::COLLAR_SEAT][field],
            groups[SEATS][key][field],
            "{key}: collarSeat.{field}"
        );
    }
    assert_eq!(m[meta::FIN_FOOT], groups[FIN_FOOT][key], "{key}: finFoot");
}

/// The harness's lit-room grids against the study's, cell for cell, with their parameters and tones.
pub fn check_lit(rooms_json: &Value, lit: &Value) {
    let n = rooms_json[rooms::N].as_u64().unwrap() as usize;
    assert_eq!(lit[CELLS], json!(n), "cells a side");
    let ours = rooms_json[rooms::GRIDS].as_array().unwrap();
    let theirs = lit[GRIDS].as_array().unwrap();
    assert_eq!(ours.len(), theirs.len(), "the grids");
    for (k, (g, l)) in ours.iter().zip(theirs).enumerate() {
        assert_eq!(g[BASE], l[BASE], "grid {k}: base");
        assert_eq!(g[SPAN], l[SPAN], "grid {k}: span");
        assert_eq!(g[rooms::TONES], l[rooms::TONES], "grid {k}: tones");
        let rows = g[rooms::ROWS].as_array().unwrap();
        assert_eq!(rows.len(), n, "grid {k}: rows");
        for (r, row) in rows.iter().enumerate() {
            let tone: Vec<char> = l[TONE][r].as_str().unwrap().chars().collect();
            let blind: Vec<char> = l[BLIND][r].as_str().unwrap().chars().collect();
            let want: String = tone.iter().zip(&blind).map(|(t, b)| cell(*t, *b)).collect();
            assert_eq!(row.as_str().unwrap(), want, "grid {k} row {r}");
        }
    }
    println!("rooms: {} grids equal the study's lit.json cell for cell", ours.len());
}

/// One cell in `rooms.json`'s letters from `lit.json`'s tone and blind characters.
fn cell(tone: char, blind: char) -> char {
    if tone == DARK {
        assert_eq!(blind, DARK, "a dark cell has no blind");
        return rooms::UNLIT;
    }
    let tone = tone.to_digit(RADIX).unwrap();
    let blind = blind.to_digit(RADIX).unwrap();
    let slot = if blind == 0 { 0 } else { blind - 1 };
    char::from_u32(u32::from(rooms::FIRST) + tone * rooms::SLOTS + slot).unwrap()
}
