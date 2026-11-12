//! The drift test of the rib frames' ported constants (`seoul_roof::ribs::{follow, stations, rib, face}::DATUMS`):
//! each row's Python statement still assigns what the Rust constant holds (a statement moved off its cited line is
//! printed, not failed). The Python is read here only, through `pysource`; the tool never reads a `.py` file.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::PySource;
use seoul_core::consts::PyValue;
use seoul_roof::ribs::{face, follow, rib, stations};

#[test]
fn every_ribs_datum_matches_its_python() {
    for d in [follow::DATUMS, stations::DATUMS, rib::DATUMS, face::DATUMS].concat() {
        let src = PySource::load(&support::repo(), d.file).unwrap();
        let line = src.statement(d.name).unwrap_or_else(|e| panic!("{e}")).line;
        match d.value {
            PyValue::Str(v) => assert_eq!(src.string(d.name).unwrap(), v, "{}", d.name),
            PyValue::Float(v) => {
                let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
                let literal = text.trim().replace('_', "");
                assert_eq!(
                    literal.parse::<f64>().ok(),
                    Some(v),
                    "{}: the Python assigns {text}",
                    d.name
                );
            }
            PyValue::Int(v) => {
                let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
                let literal = text.trim().replace('_', "");
                assert_eq!(
                    literal.parse::<i64>().ok(),
                    Some(v),
                    "{}: the Python assigns {text}",
                    d.name
                );
            }
            other => panic!("{}: a ribs datum is a literal, not {other:?}", d.name),
        }
        if line != d.line {
            println!("ribs: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
    }
}
