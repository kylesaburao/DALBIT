//! Guard: every Kit value the frozen Python Seoul Production generator (`studio/context/seoul_production*.py`) reads as
//! text, read through the `kit` crate by path and compared with `fixtures/kit_inputs.txt`, the values the committed
//! Production pages were generated from. A changed value fails naming its path, old and new value; the Rust Production
//! port (docs/builders/rust.md) is what regenerates the pages. The test prints the full list it checked.
//!
//! The reads, by the Python's own files:
//! - `_fixtures.py`: `Kit.Detail`'s beam, laser and bar-unit sizes (`KIT_BEAM_*`, `KIT_LASER_*`, `KIT_UNIT`) and
//!   `Kit.Light` `ClubHead`, `ClubPar` and `ClubStrobe` (`Angle`, `Range`, `Shadows`; `absent` when the spec has none).
//! - `seoul_production.py` `_kit_number`: `Detail.LASER_HEAD_CLEAR` and the `Show`/`Cones` pan, tilt and acceleration.
//! - `_rams.py`: `ShowVenues.hanmadang.Ripple.Travel`.
//! - `_kitrig.py`: `ShowVenues.hanmadang.Rig` (every leaf) and `LaserRigNames` (every leaf).
//! - `_checks.py`: the names of every `Kit.<table>.Finish` entry and of `Kit.Palette`'s entries.
//!
//! `Detail.Fixture` is read from the Production tables (the plan), not from Kit.luau text, so it isn't pinned here.
//!
//! `cargo test -p seoul-production --test kit_inputs`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use kit::{Kit, Table, Value};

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
    &["ShowVenues", "hanmadang", "Ripple", "Travel"],
];
const LEAF_TABLES: &[&[&str]] = &[&["ShowVenues", "hanmadang", "Rig"], &["LaserRigNames"]];
const FINISH: &str = "Finish";
const PALETTE: &str = "Palette";

fn show(v: &Value) -> String {
    match v {
        Value::Number(n) => n.to_string(),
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

fn names(table: &Table) -> String {
    let all: Vec<String> = table.entries.keys().map(ToString::to_string).collect();
    format!("[{}]", all.join(" ").replace('.', ""))
}

fn collect(kit: &Kit) -> BTreeMap<String, String> {
    let mut out = BTreeMap::new();
    for name in DETAIL {
        let path = ["Detail", name];
        match kit.value(&path) {
            Ok(v) => {
                out.insert(dotted(&path), show(&v));
            }
            Err(e) => println!("ERR {} {e:?}", dotted(&path)),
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
            Err(e) => println!("ERR {} {e:?}", dotted(path)),
        }
    }
    for path in LEAF_TABLES {
        leaves(&format!("{}", dotted(path)), &kit.table(path).unwrap(), &mut out);
    }
    let pal = Kit::load_module(&support::repo(), kit::KIT_MODULES[1], "KitPalette").unwrap();
    match pal.table(&[]) {
        Ok(t) => {
            out.insert(format!("{ROOT}.{PALETTE} names"), names(&t));
        }
        Err(e) => println!("ERR palette module {e:?}"),
    }
    let top = match kit.table(&[]) {
        Ok(t) => t,
        Err(e) => {
            println!("ERR top {e:?}");
            return out;
        }
    };
    for (key, value) in &top.entries {
        if let Value::Table(t) = value
            && let Some(Value::Table(finish)) = t.field(FINISH)
        {
            out.insert(format!("{ROOT}{key}.{FINISH} names"), names(finish));
        }
    }
    out
}

fn snapshot() -> BTreeMap<String, String> {
    let text = fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(SNAPSHOT)).unwrap();
    text.lines()
        .filter_map(|line| line.split_once(" = "))
        .map(|(k, v)| (k.to_owned(), v.to_owned()))
        .collect()
}

#[test]
fn the_kit_values_production_reads_are_the_pages() {
    let now = collect(&Kit::load(&support::repo()).unwrap());
    for (path, value) in &now {
        println!("{path} = {value}");
    }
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
