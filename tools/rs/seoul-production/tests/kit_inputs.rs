//! Guard: every Kit value the frozen Python Seoul Production generator (`studio/context/seoul_production*.py`) reads as
//! text, read through the `kit` crate by path and compared with `fixtures/kit_inputs.txt`, the values the committed
//! Production pages were generated from. A changed value fails naming its path, old and new value; the Rust Production
//! port (docs/builders/rust.md) is what regenerates the pages. The test prints the full list it checked.
//!
//! The reads, by the Python's own files:
//! - `_fixtures.py`: `Kit.Detail`'s beam, laser and bar-unit sizes (`KIT_BEAM_*`, `KIT_LASER_*`, `KIT_UNIT`) and
//!   `Kit.Light` `ClubHead`, `ClubPar` and `ClubStrobe` (`Angle`, `Range`, `Shadows`; `absent` when the spec has none).
//! - `seoul_production.py` `_kit_number`: `Detail.LASER_HEAD_CLEAR` and the `Show`/`Cones` pan, tilt and acceleration and the
//!   tilt past straight down (`HeadTiltPastDown`).
//! - `_rams.py`: `ShowVenues.hanmadang.Ripple.Travel`.
//! - `_kitrig.py`: `ShowVenues.hanmadang.Rig` (every leaf) and `LaserRigNames` (every leaf).
//! - `_checks.py`: the names of `Kit.Palette`'s entries (whole: the Palette is frozen, so growth is a real event) and,
//!   for each Kit finish a Production finish names (`FINISH_NAMES`), whether that entry exists in its table's `Finish`.
//!   The Python reads every table's `Finish` names but looks up only those, so other finishes can come and go.
//!
//! `Detail.Fixture` is read from the Production tables (the plan), not from Kit.luau text, so it isn't pinned here.
//!
//! `cargo test -p seoul-production --test kit_inputs`
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/head_limits.rs"]
mod head_limits;

use std::collections::BTreeMap;
use std::fs;
use std::path::PathBuf;

use kit::{Key, Kit, Table, Value};

/// The committed snapshot: one `path = value` line per pinned value.
const SNAPSHOT: &str = "tests/fixtures/kit_inputs.txt";
/// The root of every path.
const ROOT: &str = "Kit";
/// A value a table doesn't have.
const ABSENT: &str = "absent";

const DETAIL: &[&str] = &[
    "BEAM_CORE_W",
    "BEAM_GLOW_W",
    "BEAM_T",
    "BEAM_GLOW_T",
    "LASER_WIDTH",
    "LASER_T",
    "LASER_UNIT_L",
    "LASER_UNIT_H",
    "LASER_UNIT_D",
    "LASER_UNIT_LENSES",
    "LASER_UNIT_PITCH",
    "LASER_LENS",
    "LASER_STAND",
    "HEAD_YOKE_T",
    "LASER_HEAD_CLEAR",
];
const LIGHTS: &[&str] = &["ClubHead", "ClubPar", "ClubStrobe"];
const LIGHT_FIELDS: &[&str] = &["Angle", "Range", "Shadows"];
const NUMBERS: &[&[&str]] = &[
    &["ClubLife", "Show", "PanHalfTurns"],
    &["ClubLife", "Rave", "Cones", "MomentPanSpeed"],
    &["ClubLife", "Rave", "Cones", "MomentTiltSpeed"],
    &["ClubLife", "Rave", "Cones", "MomentAccel"],
    &["ClubLife", "Rave", "Cones", "HeadTiltPastDown"],
    &["ShowVenues", "hanmadang", "Ripple", "Travel"],
];
const LEAF_TABLES: &[&[&str]] = &[&["ShowVenues", "hanmadang", "Rig"], &["LaserRigNames"]];
const FINISH: &str = "Finish";
/// The `(table, entry)` of every `K:<table>.<entry>` finish the Production Python names: `seoul_production.py`
/// `FINISH` has one (`tower_white`), and no other `seoul_production*.py` names a `K:` finish. The frozen Python is this
/// list's one home until the Rust port.
const FINISH_NAMES: &[(&str, &str)] = &[("SeoulTowers", "TowerWhite")];
const PALETTE: &str = "Palette";

/// The variable naming this crate's folder: cargo test sets it, and so does the suite script
/// (`studio/context/tests/production_kit_inputs.sh`) that runs a cached build. It is read as the test runs, never with
/// `env!`, so a build shared between checkouts (tools/rs/README.md "prebuilt") reads the checkout it runs in.
const MANIFEST_DIR_VAR: &str = "CARGO_MANIFEST_DIR";

/// This crate's folder, from [`MANIFEST_DIR_VAR`].
fn crate_dir() -> PathBuf {
    std::env::var_os(MANIFEST_DIR_VAR)
        .map(PathBuf::from)
        .unwrap_or_else(|| panic!("{MANIFEST_DIR_VAR} is unset: run through cargo test or the suite script"))
}

/// The repo's root.
fn repo() -> PathBuf {
    crate_dir().join("../../..")
}

fn show(v: &Value) -> String {
    match v {
        Value::Number(n) => n.to_string(),
        Value::Bool(b) => b.to_string(),
        Value::Str(s) => format!("{s:?}"),
        other => format!("{other:?}"),
    }
}

fn dotted(path: &[&str]) -> String {
    format!("{ROOT}.{}", path.join("."))
}

/// Every leaf under `table`, as `path -> value`.
fn leaves(prefix: &str, table: &Table, out: &mut BTreeMap<String, String>) {
    for (key, value) in &table.entries {
        let at = format!("{prefix}{key}");
        match value {
            Value::Table(t) => leaves(&at, t, out),
            leaf => {
                out.insert(at, show(leaf));
            }
        }
    }
}

/// A table's key names, space separated, in Key order.
fn names(keys: &[Key]) -> String {
    let all: Vec<String> = keys
        .iter()
        .map(|key| match key {
            Key::Name(name) => name.clone(),
            Key::Index(i) => format!("[{i}]"),
        })
        .collect();
    format!("[{}]", all.join(" "))
}

/// Every pinned value as `path -> value`, and each path Kit couldn't read as a message: a path that fails here is a
/// path the guard would otherwise stop pinning.
fn collect(kit: &Kit) -> (BTreeMap<String, String>, Vec<String>) {
    let mut out = BTreeMap::new();
    let mut errors = Vec::new();
    for name in DETAIL {
        let path = ["Detail", name];
        match kit.value(&path) {
            Ok(v) => {
                out.insert(dotted(&path), show(&v));
            }
            Err(e) => errors.push(format!("{} can't be read: {e:?}", dotted(&path))),
        }
    }
    for light in LIGHTS {
        let spec = kit.table(&["Light", light]).unwrap();
        for field in LIGHT_FIELDS {
            let v = spec.field(field).map_or_else(|| ABSENT.to_owned(), show);
            out.insert(dotted(&["Light", light, field]), v);
        }
    }
    for path in NUMBERS {
        match kit.value(path) {
            Ok(v) => {
                out.insert(dotted(path), show(&v));
            }
            Err(e) => errors.push(format!("{} can't be read: {e:?}", dotted(path))),
        }
    }
    for path in LEAF_TABLES {
        leaves(&dotted(path), &kit.table(path).unwrap(), &mut out);
    }
    let pal = Kit::load_module(&repo(), kit::PALETTE_MODULE, "KitPalette").unwrap();
    match pal.keys(&[]) {
        Ok(keys) => {
            out.insert(format!("{ROOT}.{PALETTE} names"), names(&keys));
        }
        Err(e) => errors.push(format!("{ROOT}.{PALETTE} can't be read: {e:?}")),
    }
    for (table, entry) in FINISH_NAMES {
        match kit.keys(&[table, FINISH]) {
            Ok(entries) => {
                let has = entries.contains(&Key::Name((*entry).to_owned()));
                out.insert(format!("{ROOT}.{table}.{FINISH} has {entry}"), has.to_string());
            }
            Err(e) => errors.push(format!("{ROOT}.{table}.{FINISH} can't be read: {e:?}")),
        }
    }
    (out, errors)
}

fn snapshot() -> BTreeMap<String, String> {
    let text = fs::read_to_string(crate_dir().join(SNAPSHOT)).unwrap();
    text.lines()
        .filter_map(|line| line.split_once(" = "))
        .map(|(k, v)| (k.to_owned(), v.to_owned()))
        .collect()
}

#[test]
fn the_kit_values_production_reads_are_the_pages() {
    let (now, errors) = collect(&Kit::load(&repo()).unwrap());
    for (path, value) in &now {
        println!("{path} = {value}");
    }
    assert!(errors.is_empty(), "{}", errors.join("\n"));
    let then = snapshot();
    let mut changed = Vec::new();
    for path in now.keys().chain(then.keys()).collect::<std::collections::BTreeSet<_>>() {
        let (old, new) = (then.get(path), now.get(path));
        if old != new {
            changed.push(format!(
                "{path} changed ({} -> {}): the Seoul Production pages were generated from it; regenerating them \
                 needs the Rust Production port (docs/builders/rust.md)",
                old.map_or(ABSENT, String::as_str),
                new.map_or(ABSENT, String::as_str)
            ));
        }
    }
    assert!(changed.is_empty(), "{}", changed.join("\n"));
    println!("{} Kit values checked", now.len());
}
