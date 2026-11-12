//! The drift test of the deck's ported constants (`seoul_roof::deck::consts::{DATUMS, DERIVED}`): each Python
//! statement still assigns what the Rust constant holds, and each derived value's expression is the one the Rust
//! derives (a statement moved off its cited line is printed, not failed). The Python is read here only, through
//! `pysource`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::PySource;
use seoul_core::consts::PyValue;
use seoul_roof::deck::consts::{DATUMS, DECK_BASE_PY, DERIVED};

fn literal(src: &PySource, name: &str) -> String {
    src.expr(name).unwrap_or_else(|e| panic!("{e}")).trim().replace('_', "")
}

#[test]
fn every_deck_datum_matches_its_python() {
    let src = PySource::load(&support::repo(), DECK_BASE_PY).unwrap();
    for d in DATUMS {
        let line = src.statement(d.name).unwrap_or_else(|e| panic!("{e}")).line;
        let text = literal(&src, d.name);
        match d.value {
            PyValue::Float(v) => assert_eq!(text.parse::<f64>().ok(), Some(v), "{}: {text}", d.name),
            PyValue::Int(v) => assert_eq!(text.parse::<i64>().ok(), Some(v), "{}: {text}", d.name),
            other => panic!("{}: a deck datum is a number, not {other:?}", d.name),
        }
        if line != d.line {
            println!("deck: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
    }
}

#[test]
fn every_derived_deck_value_keeps_its_expression() {
    let src = PySource::load(&support::repo(), DECK_BASE_PY).unwrap();
    for (name, line, expr) in DERIVED {
        assert_eq!(src.expr(name).unwrap().trim(), *expr, "{name}");
        let at = src.statement(name).unwrap().line;
        if at != *line {
            println!("deck: {name} moved to {DECK_BASE_PY}:{at} (cited {line})");
        }
    }
}
