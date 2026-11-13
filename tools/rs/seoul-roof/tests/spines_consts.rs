//! The drift test of the spines' ported constants (`seoul_roof::spines::consts::DATUMS`, `SPINE_UNDER_AT`, the
//! crown's prism constants and `MEMBER_DEPTH`): each Python statement still assigns what the Rust constant holds (a
//! statement moved off its cited line is printed, not failed). The Python is read here only, through `pysource`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::{PySource, numbers};
use seoul_core::consts::PyValue;
use seoul_roof::names::keepout::MEMBER_DEPTH;
use seoul_roof::spines::consts::{DATUMS, ROOF_PY, SPINE_UNDER_AT};
use seoul_roof::spines::crown::{LENGTH_EPS, PARALLEL_EPS, WEDGE_PITCH_DEG};

#[test]
fn every_spine_datum_matches_its_python() {
    for d in DATUMS {
        let src = PySource::load(&support::repo(), d.file).unwrap();
        let line = src.statement(d.name).unwrap_or_else(|e| panic!("{e}")).line;
        let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
        let literal = text.trim().replace('_', "");
        match d.value {
            PyValue::Float(v) => assert_eq!(literal.parse::<f64>().ok(), Some(v), "{}: {text}", d.name),
            PyValue::Int(v) => assert_eq!(literal.parse::<i64>().ok(), Some(v), "{}: {text}", d.name),
            PyValue::Str(v) => assert_eq!(src.string(d.name).unwrap(), v, "{}", d.name),
            other => panic!("{}: a spine datum is a literal, not {other:?}", d.name),
        }
        if line != d.line {
            println!("spines: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
    }
}

#[test]
fn the_list_and_borrowed_constants_match_their_python() {
    let roof = PySource::load(&support::repo(), ROOF_PY).unwrap();
    assert_eq!(numbers(&roof.expr("SPINE_UNDER_AT").unwrap()), SPINE_UNDER_AT.to_vec());
    let parts = PySource::load(&support::repo(), "studio/context/seoul_stadium_parts.py").unwrap();
    assert_eq!(parts.number("PARALLEL_EPS", &[]).unwrap(), PARALLEL_EPS);
    assert_eq!(parts.number("WEDGE_PITCH_DEG", &[]).unwrap(), WEDGE_PITCH_DEG);
    let geom = PySource::load(&support::repo(), "studio/context/seoul_stadium_geom.py").unwrap();
    assert_eq!(geom.number("LENGTH_EPS", &[]).unwrap(), LENGTH_EPS);
    let deck = PySource::load(&support::repo(), "studio/context/seoul_roof_deck_base.py").unwrap();
    assert_eq!(deck.number("MEMBER_DEPTH", &[]).unwrap(), MEMBER_DEPTH);
}
