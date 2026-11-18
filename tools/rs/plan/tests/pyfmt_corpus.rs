//! `plan::pyfmt` against CPython: every case of the committed corpus (`fixtures/pyfmt_corpus.txt`, CPython 3.15's own
//! output for floats given by their bits, ints and strings, with exact binary ties, negatives that round to zero and
//! `-0.0`) must come out byte for byte. A line is `kind input spec<TAB>python's text`: `f` a float's bits in hex, `i`
//! an int, `s` a string padded by the spec (Python's text ends at a `|`), `e` a string for `html.escape`.
//! Run: `cargo test -p plan --test pyfmt_corpus` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use plan::num::{Float, Int, Num};
use plan::pyfmt;

/// The corpus.
const CORPUS: &str = include_str!("fixtures/pyfmt_corpus.txt");
/// Python's padded strings end at this mark (so trailing spaces stay visible).
const END: char = '|';

/// The text `spec` gives `x`.
fn format(x: Num, spec: &str) -> String {
    match spec {
        "repr" => pyfmt::repr(x),
        "g" => pyfmt::general(x),
        "5.2f" => pyfmt::fixed_width(x, 5, 2),
        "5.1f" => pyfmt::fixed_width(x, 5, 1),
        "2" | "2d" => pyfmt::width(x, 2),
        "5" => pyfmt::width(x, 5),
        fixed => {
            let places = fixed.strip_prefix('.').and_then(|p| p.strip_suffix('f')).unwrap();
            pyfmt::fixed(x, places.parse().unwrap())
        }
    }
}

#[test]
fn every_corpus_case_matches_cpython() {
    let mut failures = Vec::new();
    let mut cases = 0;
    for line in CORPUS.lines().filter(|l| !l.starts_with('#')) {
        let (case, want) = line.split_once('\t').unwrap();
        let (kind, rest) = case.split_once(' ').unwrap();
        let got = match kind {
            "f" | "i" => {
                let (input, spec) = rest.split_once(' ').unwrap();
                let x = if kind == "f" {
                    Float(f64::from_bits(u64::from_str_radix(input, 16).unwrap()))
                } else {
                    Int(input.parse().unwrap())
                };
                format(x, spec)
            }
            "s" => {
                let (text, spec) = rest.rsplit_once(' ').unwrap();
                let width = spec.trim_end_matches('s').parse().unwrap();
                let mut padded = pyfmt::pad(text, width);
                padded.push(END);
                padded
            }
            "e" => pyfmt::escape(rest),
            other => panic!("unknown kind {other:?}"),
        };
        cases += 1;
        if got != want {
            failures.push(format!("{case}: python {want:?}, rust {got:?}"));
        }
    }
    assert!(cases > 0, "the corpus is empty");
    assert!(
        failures.is_empty(),
        "{} of {cases} cases differ:\n{}",
        failures.len(),
        failures.join("\n")
    );
}
