//! The finish keys against the Python (exact): every key of the committed dump of `oracle/dump_finishes.py`
//! (`tests/fixtures/finishes.json`, the keys the committed Seoul pages held at the dump, tone variants included), or a
//! new one named by `SEOUL_ORACLE_FINISHES`, resolved by `Finishes` to the same material, transparency and opaque:
//!   python3 -E -B tools/rs/seoul-core/oracle/dump_finishes.py <repo> <out.json>
//!   SEOUL_ORACLE_FINISHES=<out.json> cargo test -p seoul-core --test finishes_oracle
//! Hermetic: the sidecar (`tests/fixtures/finishes.inputs`) holds the fingerprint of the keys' swatch sources at the
//! dump (`oracle::finishes_fingerprint`); when one has moved the test prints `STALE ORACLE finishes` and passes.
//! Also each ported constant against its line in `seoul_rows_finish.py`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use pysource::{PySource, PyValue};
use seoul_core::finishes::swatch::{SEE_THROUGH, SELF_LIT, TRANSPARENCY};
use seoul_core::finishes::{CONTEXT_PATH, FINISH_TABLE, FinishKey, Finishes, PALETTE_TABLE};
use seoul_core::oracle;
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV_VAR: &str = "SEOUL_ORACLE_FINISHES";
/// The committed dump.
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/finishes.json");
/// The fixture's name in a STALE line.
const NAME: &str = "finishes";
/// The Python module ported.
const PYTHON: &str = "studio/context/seoul_rows_finish.py";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

#[test]
fn every_page_key_resolves_as_the_python_does() {
    let explicit = std::env::var(ENV_VAR).ok();
    let path = explicit.clone().unwrap_or_else(|| FIXTURE.to_owned());
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let dump = dump.as_object().unwrap();
    let finishes = Finishes::load(&repo()).unwrap();
    let keys: Vec<FinishKey> = dump.keys().map(|k| FinishKey::parse(k).unwrap()).collect();
    if explicit.is_none() {
        let live = oracle::finishes_fingerprint(&finishes, &keys).unwrap();
        if oracle::check(NAME, Path::new(FIXTURE), live).unwrap() != oracle::Freshness::Fresh {
            return;
        }
    }
    let mut mismatches = Vec::new();
    for (text, want) in dump {
        let key = FinishKey::parse(text).unwrap();
        assert_eq!(key.to_string(), *text, "a key's text round-trips");
        let swatch = finishes.swatch(&key).unwrap();
        let transparency: f64 = want["transparency"].as_str().unwrap().parse().unwrap();
        if swatch.material != want["material"].as_str().unwrap()
            || swatch.transparency.to_bits() != transparency.to_bits()
            || swatch.opaque() != want["opaque"].as_bool().unwrap()
        {
            mismatches.push(format!(
                "{text}: rust {swatch:?} opaque {}, python {want}",
                swatch.opaque()
            ));
        }
    }
    assert!(mismatches.is_empty(), "{}", mismatches.join("\n"));
    assert!(!dump.is_empty());
}

#[test]
fn ported_constants_match_the_python() {
    let py = PySource::load(&repo(), PYTHON).unwrap();
    let text = |name: &str| py.string(name).unwrap();
    let strings = |name: &str| match py.value(name, &[]).unwrap() {
        PyValue::Tuple(items) => items
            .into_iter()
            .map(|v| match v {
                PyValue::Str(s) => s,
                other => panic!("{name}: {other:?}"),
            })
            .collect::<Vec<_>>(),
        other => panic!("{name}: {other:?}"),
    };
    assert_eq!(text("FINISH_TABLE"), FINISH_TABLE);
    assert_eq!(text("PALETTE_TABLE"), PALETTE_TABLE);
    assert_eq!(text("TRANSPARENCY"), TRANSPARENCY);
    assert_eq!(strings("SEE_THROUGH"), SEE_THROUGH);
    assert_eq!(strings("SELF_LIT"), SELF_LIT);
    let context = py.statement("CONTEXT_PATH").unwrap();
    let file = Path::new(CONTEXT_PATH).file_name().unwrap().to_str().unwrap();
    assert!(context.expr.contains(&format!("\"{file}\"")), "{}", context.text);
}
