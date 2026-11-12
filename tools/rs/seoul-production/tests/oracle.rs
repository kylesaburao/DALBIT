//! The lowered rig envelopes against the Python's (spec 3c, item 6; the user, "Lower the rig columns"): the dump of
//! `oracle/dump_rig_envelopes.py` named by `SEOUL_ORACLE_RIG_ENVELOPES`. Ids, roles, order and `Exposed` exactly;
//! every number within [`ABS_TOL`] (the spec's: the box rows are rounded exactly before geometry, and after them only
//! the libm calls, `atan2`, `cos`, `sin` and `hypot`, may differ from CPython's in the last place). It reads the
//! committed dump (`tests/fixtures/rig_envelopes.json`, b6's dump of towerfix2's lowered portal), or a new one:
//!   python3 -I tools/rs/seoul-production/oracle/dump_rig_envelopes.py <repo> <out.json>
//!   SEOUL_ORACLE_RIG_ENVELOPES=<out.json> cargo test -p seoul-production --test oracle
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use datum::Item;
use seoul_core::consts::RoofDims;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::oracle::{self, OracleInput};
use seoul_production::detail::{ROLE_COLLECTOR, ROLE_FOOTING, ROLE_MEGACOLUMN};
use seoul_production::nodes::rig_envelopes;
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV_VAR: &str = "SEOUL_ORACLE_RIG_ENVELOPES";
/// The committed dump (`oracle/dump_rig_envelopes.py`'s output, whole).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/rig_envelopes.json");
/// The fixture's name in a STALE line.
const NAME: &str = "rig_envelopes";
/// The repo inputs the test reads (`Frames::load`'s datum items, the portal roles `members` reads and the chords the
/// Roof's trusses come from): the sidecar (`tests/fixtures/rig_envelopes.inputs`) holds their fingerprint at the dump.
const INPUTS: [OracleInput; 7] = [
    OracleInput::Datum(Item::GroundZ),
    OracleInput::Datum(Item::MPerStud),
    OracleInput::Datum(Item::FallZ),
    OracleInput::Role(ROLE_FOOTING),
    OracleInput::Role(ROLE_MEGACOLUMN),
    OracleInput::Role(ROLE_COLLECTOR),
    OracleInput::Role(RoofDims::ARCHIVE_CHORD),
];
/// The dump's key.
const OUT_KEY: &str = "rig_envelopes";
/// The spec's tolerance on numbers (3c item 6).
const ABS_TOL: f64 = 1e-9;

/// A dumped number: a repr string, or a JSON number for an int.
fn number(v: &Value, what: &str) -> f64 {
    match v {
        Value::String(s) => s.parse().unwrap_or_else(|_| panic!("{what}: {s:?} isn't a float repr")),
        Value::Number(n) => n.as_f64().unwrap(),
        other => panic!("{what}: {other} isn't a number"),
    }
}

fn triple(v: &Value, what: &str) -> [f64; 3] {
    let a = v.as_array().unwrap_or_else(|| panic!("{what} isn't a list"));
    assert_eq!(a.len(), 3, "{what}");
    [number(&a[0], what), number(&a[1], what), number(&a[2], what)]
}

fn close(got: f64, want: f64, what: &str) {
    assert!((got - want).abs() <= ABS_TOL, "{what}: Rust {got:?}, Python {want:?}");
}

fn compare(i: usize, got: &RigEnvelope, want: &Value) {
    let at = format!("envelope {i} ({})", got.id);
    assert_eq!(want["Id"].as_str(), Some(got.id.as_str()), "{at}: Id");
    assert_eq!(want["Role"].as_str(), Some(got.role.name()), "{at}: Role");
    assert_eq!(
        want.get("Exposed").and_then(Value::as_str),
        got.exposed.map(|k| k.key()),
        "{at}: Exposed"
    );
    let (c, s) = (triple(&want["C"], &at), triple(&want["S"], &at));
    for (k, (g, w)) in [got.c.x, got.c.y, got.c.z].into_iter().zip(c).enumerate() {
        close(g, w, &format!("{at}: C[{k}]"));
    }
    for (k, (g, w)) in [got.s.x, got.s.y, got.s.z].into_iter().zip(s).enumerate() {
        close(g, w, &format!("{at}: S[{k}]"));
    }
    close(got.yaw, number(&want["Yaw"], &at), &format!("{at}: Yaw"));
}

#[test]
fn rig_envelopes_match_the_python() {
    let path = std::env::var(ENV_VAR).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), &support::repo(), &INPUTS).unwrap() {
        return;
    }
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let want = dump[OUT_KEY].as_array().expect("the dump's rig_envelopes list");
    let (archive, frames, trusses) = support::load();
    let got = rig_envelopes(&archive, &frames, &trusses).unwrap();
    let ids = |v: &[Value]| {
        v.iter()
            .map(|w| w["Id"].as_str().unwrap_or_default().to_owned())
            .collect::<Vec<_>>()
    };
    assert_eq!(
        got.iter().map(|e| e.id.clone()).collect::<Vec<_>>(),
        ids(want),
        "the ids in order"
    );
    for (i, (g, w)) in got.iter().zip(want).enumerate() {
        compare(i, g, w);
    }
    println!("{} rig envelopes match the Python's within {ABS_TOL:e}", got.len());
}
