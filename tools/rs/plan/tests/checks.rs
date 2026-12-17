//! The checks' stdout against `render_plan.py OUT.svg`'s (the oracle, `tests/fixtures/checks.out`, written by running
//! the Python on this tree's clean state): every line after the sheet's `WxH` line, byte for byte, and the exit
//! status. Run: `cargo test -p plan --test checks` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use plan::build::floors;
use plan::checks::kit::Kit;
use plan::checks::run;
use plan::checks::walk::walk_report;

/// The Python's stdout.
const ORACLE: &str = include_str!("fixtures/checks.out");

/// The oracle's lines from the first starting with `from`.
fn oracle_from(from: &str) -> String {
    let at = ORACLE.find(from).unwrap();
    ORACLE[at..].to_owned()
}

#[test]
fn the_walkability_lines_are_the_pythons() {
    let reg = floors().registry;
    let mut out = Vec::new();
    walk_report(&reg, &mut out).unwrap();
    assert_eq!(String::from_utf8(out).unwrap(), oracle_from("walkability main"));
}

#[test]
fn every_check_line_is_the_pythons() {
    let reg = floors().registry;
    let mut out = Vec::new();
    assert_eq!(run(&reg, &Kit::of_this_checkout(), &mut out).unwrap(), 0);
    let got = String::from_utf8(out).unwrap();
    // the Python prints the sheet's `WxH` line first, which `run` leaves to the sheet
    let want = ORACLE.split_once('\n').unwrap().1;
    assert_eq!(got, want);
}
