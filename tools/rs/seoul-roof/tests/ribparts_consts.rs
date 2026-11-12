//! The drift test of the rib parts' ported constants (`seoul_roof::ribs::{nodes, cross_lay}::DATUMS`): each row's Python
//! statement still assigns what the Rust constant holds (a literal, or an expression's text whitespace aside; a
//! statement moved off its cited line is printed, not failed). The Python is read here only, through `pysource`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::PySource;
use seoul_core::consts::PyValue;
use seoul_roof::ribs::{cross_lay, nodes};

/// Text with its whitespace taken out.
fn bare(text: &str) -> String {
    text.chars().filter(|c| !c.is_whitespace()).collect()
}

#[test]
fn every_rib_parts_datum_matches_its_python() {
    for d in [nodes::DATUMS, cross_lay::DATUMS].concat() {
        let src = PySource::load(&support::repo(), d.file).unwrap();
        let line = src.statement(d.name).unwrap_or_else(|e| panic!("{e}")).line;
        let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
        let literal = text.trim().replace('_', "");
        match d.value {
            PyValue::Float(v) => assert_eq!(literal.parse::<f64>().ok(), Some(v), "{}: {text}", d.name),
            PyValue::Int(v) => assert_eq!(literal.parse::<i64>().ok(), Some(v), "{}: {text}", d.name),
            PyValue::Expr(e) => assert_eq!(bare(&text), bare(e), "{}", d.name),
            other => panic!(
                "{}: a rib parts datum is a literal or an expression, not {other:?}",
                d.name
            ),
        }
        if line != d.line {
            println!("rib parts: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
    }
}
