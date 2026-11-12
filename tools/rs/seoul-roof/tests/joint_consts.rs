//! The drift test of the joint module's ported constants (`seoul_roof::joint::DATUMS`): each row's Python statement
//! still assigns what the Rust constant holds (a statement moved off its cited line is printed, not failed). The Python
//! is read here only, through `pysource`; the tool never reads a `.py` file.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::PySource;
use seoul_core::consts::PyValue;
use seoul_roof::joint::DATUMS;

#[test]
fn every_joint_datum_matches_its_python() {
    for d in DATUMS {
        let src = PySource::load(&support::repo(), d.file).unwrap();
        let line = src.statement(d.name).unwrap_or_else(|e| panic!("{e}")).line;
        let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
        let literal = text.trim().replace('_', "");
        match d.value {
            PyValue::Float(v) => assert_eq!(
                literal.parse::<f64>().ok(),
                Some(v),
                "{}: the Python assigns {text}",
                d.name
            ),
            PyValue::Int(v) => assert_eq!(
                literal.parse::<i64>().ok(),
                Some(v),
                "{}: the Python assigns {text}",
                d.name
            ),
            other => panic!("{}: a joint datum is a number literal, not {other:?}", d.name),
        }
        if line != d.line {
            println!("joint: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
    }
}
