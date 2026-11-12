//! The seat constants and stadium dims (spec 3d) held to their Python text, so a Python edit fails `cargo test` until
//! the port follows: each named constant against its line, each formula evaluated by `pysource` on the port's own
//! inputs against the port's result, and each link the port follows by hand against its expression. Also
//! `kit_scalar`'s reading of Kit (the first `\tNAME = <number>,` line of Kit.luau, `kit_text`'s first file) against
//! the kit crate's `Detail` entry, `TowerKey`'s names against `TOWERS`, and the datum item id convention against the
//! datum crate's.
//!
//! Against the Python's imported values (exact): the committed dump of `oracle/dump_seat_datum.py`
//! (`tests/fixtures/seat_datum.json`), or a new one named by `SEOUL_ORACLE_SEAT_DATUM`:
//!   python3 -I tools/rs/seoul-core/oracle/dump_seat_datum.py <repo> <out.json>
//!   SEOUL_ORACLE_SEAT_DATUM=<out.json> cargo test -p seoul-core --test datum
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use datum::{Datum, Item, TIER};
use kit::Kit;
use pysource::{Binding, PySource, PyValue};
use seoul_core::consts::kit_refs::{GLASS_T_PATH, SEAM_W_PATH};
use seoul_core::consts::seat::{SHOE_MARGIN, SLOT_W, STONE_SHOE_DEPTH, SeatDerived};
use seoul_core::consts::stadium::{ARRIVAL, DRUM_TOP, FIN_R0, FIN_R1, GALLERIES, GLAZING_R, GLAZING_T, Gallery};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::oracle::{self, OracleInput};
use seoul_core::sources::datum_item;
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV_VAR: &str = "SEOUL_ORACLE_SEAT_DATUM";
/// The committed dump (`oracle/dump_seat_datum.py`'s output, whole).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/seat_datum.json");
/// The fixture's name in a STALE line.
const NAME: &str = "seat_datum";
/// The repo inputs the oracle test reads (`SeatDerived`'s): the sidecar (`tests/fixtures/seat_datum.inputs`) holds
/// their fingerprint at the dump. The other values it compares are the port's constants, code.
const INPUTS: [OracleInput; 3] = [
    OracleInput::Datum(Item::Tier),
    OracleInput::Kit(&GLASS_T_PATH),
    OracleInput::Kit(&SEAM_W_PATH),
];
/// Kit.luau under the repo (`kit_source.KIT_MODULES[0]`).
const KIT_LUAU: &str = "studio/build/Kit.luau";
/// The Python files.
const ROOF_SEAT: &str = "studio/context/seoul_towers_roof_seat.py";
const ROOF_DIMS: &str = "studio/context/seoul_roof_dims.py";
const ROOF_FILL: &str = "studio/context/seoul_towers_roof_fill.py";
const TOWERS_VALUES: &str = "studio/context/seoul_towers_values.py";
const STADIUM_DIMS: &str = "studio/context/seoul_stadium_dims.py";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn py(file: &str) -> PySource {
    PySource::load(&repo(), file).unwrap()
}

fn kit_datum() -> (Kit, Datum) {
    (Kit::load(&repo()).unwrap(), Datum::load(&repo()).unwrap())
}

/// `seoul_towers_values.kit_scalar(name)` over Kit.luau's text: the first `^\t<name> = (-?[\d.]+),` line.
fn kit_scalar(text: &str, name: &str) -> f64 {
    let prefix = format!("\t{name} = ");
    text.lines()
        .find_map(|l| {
            l.strip_prefix(&prefix)
                .and_then(|r| r.split_once(','))
                .map(|(v, _)| v.to_owned())
        })
        .and_then(|v| v.parse().ok())
        .unwrap()
}

fn bits(a: f64, b: f64, what: &str) {
    assert_eq!(a.to_bits(), b.to_bits(), "{what}: port {a:?}, Python {b:?}");
}

#[test]
fn the_seat_constants_and_formulas_are_the_pythons() {
    let (seat, dims, fill, values) = (py(ROOF_SEAT), py(ROOF_DIMS), py(ROOF_FILL), py(TOWERS_VALUES));
    bits(SLOT_W, seat.number("SLOT_W", &[]).unwrap(), "SLOT_W");
    bits(
        SHOE_MARGIN,
        seat.number("SHOE_MARGIN", &[]).unwrap(),
        "SHOE_MARGIN (seat)",
    );
    bits(
        SHOE_MARGIN,
        dims.number("SHOE_MARGIN", &[]).unwrap(),
        "SHOE_MARGIN (roof dims)",
    );
    bits(
        STONE_SHOE_DEPTH,
        seat.number("STONE_SHOE_DEPTH", &[]).unwrap(),
        "STONE_SHOE_DEPTH",
    );
    // The links followed by hand.
    seat.expect("SHOE_DEPTH", "RF.DEEP").unwrap();
    fill.expect("GLASS_IN", "ST.TIER[\"glass_in\"]").unwrap();
    fill.expect("GLASS_T", "ST.KIT_GLASS_T").unwrap();
    values.expect("TIER", "CP[\"TIER\"]").unwrap();
    values.expect("KIT_GLASS_T", "kit_scalar(\"GLASS_T\")").unwrap();
    values.expect("SEAM_W", "kit_scalar(\"SEAM_W\")").unwrap();
    // The formulas, on the port's inputs.
    let (kit, datum) = kit_datum();
    let derived = SeatDerived::new(&kit, &datum).unwrap();
    let glass_t = kit.number(&GLASS_T_PATH).unwrap();
    let deep = fill
        .number(
            "DEEP",
            &[
                Binding {
                    name: "GLASS_IN",
                    value: TIER.glass_in,
                },
                Binding {
                    name: "GLASS_T",
                    value: glass_t,
                },
            ],
        )
        .unwrap();
    bits(derived.shoe_depth.value, deep, "SHOE_DEPTH");
    let seam = Binding {
        name: "SEAM_W",
        value: kit.number(&SEAM_W_PATH).unwrap(),
    };
    bits(derived.set.value, values.number("SET", &[seam]).unwrap(), "SET");
    let text = std::fs::read_to_string(repo().join(KIT_LUAU)).unwrap();
    for path in [GLASS_T_PATH, SEAM_W_PATH] {
        bits(
            kit.number(&path).unwrap(),
            kit_scalar(&text, path[1]),
            &format!("kit_scalar {path:?}"),
        );
    }
}

fn opening(v: &PyValue) -> (String, f64, String) {
    let i = v.items().unwrap();
    (
        i[0].as_str().unwrap().to_owned(),
        i[1].as_number().unwrap(),
        i[2].as_str().unwrap().to_owned(),
    )
}

fn port(o: &Gallery) -> (String, f64, String) {
    (o.key.to_owned(), o.deg, o.source.to_owned())
}

#[test]
fn the_stadium_dims_are_the_pythons() {
    let d = py(STADIUM_DIMS);
    for (got, name) in [
        (GLAZING_R, "GLAZING_R"),
        (GLAZING_T, "GLAZING_T"),
        (FIN_R0, "FIN_R0"),
        (FIN_R1, "FIN_R1"),
        (DRUM_TOP, "DRUM_TOP"),
    ] {
        bits(got, d.number(name, &[]).unwrap(), name);
    }
    let galleries: Vec<_> = d
        .value("GALLERIES", &[])
        .unwrap()
        .items()
        .unwrap()
        .iter()
        .map(opening)
        .collect();
    assert_eq!(GALLERIES.iter().map(port).collect::<Vec<_>>(), galleries);
    assert_eq!(port(&ARRIVAL), opening(&d.value("ARRIVAL", &[]).unwrap()));
}

#[test]
fn tower_keys_and_the_datum_ids_follow_their_sources() {
    let towers = py(TOWERS_VALUES).value("TOWERS", &[]).unwrap();
    let keys: Vec<&str> = towers
        .items()
        .unwrap()
        .iter()
        .map(|t| t.items().unwrap()[0].as_str().unwrap())
        .collect();
    assert_eq!(TowerKey::ALL.map(TowerKey::key).to_vec(), keys);
    let (_, datum) = kit_datum();
    assert_eq!(datum.source(Item::Tier).unwrap().id, datum_item("TIER").unwrap());
}

fn number(v: &Value) -> f64 {
    match v {
        Value::String(s) => s.parse().unwrap(),
        Value::Number(n) => n.as_f64().unwrap(),
        other => panic!("{other} isn't a number"),
    }
}

fn dumped_opening(v: &Value) -> (String, f64, String) {
    let a = v.as_array().unwrap();
    (
        a[0].as_str().unwrap().to_owned(),
        number(&a[1]),
        a[2].as_str().unwrap().to_owned(),
    )
}

#[test]
fn the_values_are_the_pythons_imported() {
    let path = std::env::var(ENV_VAR).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), &repo(), &INPUTS).unwrap() {
        return;
    }
    let d: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let (kit, datum) = kit_datum();
    let derived = SeatDerived::new(&kit, &datum).unwrap();
    let same = |got: f64, key: &str| bits(got, number(&d[key]), key);
    same(SLOT_W, "SLOT_W");
    same(derived.shoe_depth.value, "SHOE_DEPTH");
    same(STONE_SHOE_DEPTH, "STONE_SHOE_DEPTH");
    same(SHOE_MARGIN, "SHOE_MARGIN");
    same(SHOE_MARGIN, "ROOF_DIMS_SHOE_MARGIN");
    same(derived.set.value, "SET");
    same(GLAZING_R, "GLAZING_R");
    same(GLAZING_T, "GLAZING_T");
    same(FIN_R0, "FIN_R0");
    same(FIN_R1, "FIN_R1");
    same(DRUM_TOP, "DRUM_TOP");
    let galleries: Vec<_> = d["GALLERIES"].as_array().unwrap().iter().map(dumped_opening).collect();
    assert_eq!(GALLERIES.iter().map(port).collect::<Vec<_>>(), galleries);
    assert_eq!(port(&ARRIVAL), dumped_opening(&d["ARRIVAL"]));
}
