//! The checks' stdout against the golden `tests/fixtures/checks.out`, the text `plan render OUT.svg` prints: the sheet's
//! `WxH` line, then every check's lines. The golden was proven byte for byte equal to `render_plan.py`'s stdout at the
//! switch to this tool; it is now rewritten from this crate (`plan render`'s output), so a layout change that moves a
//! count or a line fails these tests until it is blessed and its diff reviewed:
//! `cargo test -p plan --test checks -- --ignored bless` from `tools/rs`.
//! Run: `cargo test -p plan --test checks` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use plan::build::{SHEET_H, SHEET_W, floors};
use plan::checks::kit::Kit;
use plan::checks::run;
use plan::checks::walk::walk_report;

/// The golden, relative to this crate.
const GOLDEN_FILE: &str = "tests/fixtures/checks.out";
/// The golden.
const GOLDEN: &str = include_str!("fixtures/checks.out");

/// The golden's lines from the first starting with `from`.
fn golden_from(from: &str) -> String {
    let at = GOLDEN.find(from).unwrap();
    GOLDEN[at..].to_owned()
}

/// Every check's lines, as `plan render` prints them after the sheet's size line.
fn checks_text() -> String {
    let reg = floors().registry;
    let mut out = Vec::new();
    run(&reg, &Kit::of_this_checkout(), &mut out).unwrap();
    String::from_utf8(out).unwrap()
}

#[test]
fn the_walkability_lines_are_the_golden() {
    let reg = floors().registry;
    let mut out = Vec::new();
    walk_report(&reg, &mut out).unwrap();
    assert_eq!(String::from_utf8(out).unwrap(), golden_from("walkability main"));
}

#[test]
fn every_check_line_is_the_golden() {
    // `plan render` prints the sheet's `WxH` line first, which `run` leaves to the sheet
    let want = GOLDEN.split_once('\n').unwrap().1;
    assert_eq!(checks_text(), want);
}

#[test]
fn the_golden_opens_with_the_sheet_size() {
    assert_eq!(GOLDEN.lines().next().unwrap(), format!("{SHEET_W}x{SHEET_H}"));
}

/// Writes the golden from this crate's output (the command is in this file's doc).
#[test]
#[ignore = "writes the golden"]
fn bless() {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(GOLDEN_FILE);
    std::fs::write(path, format!("{SHEET_W}x{SHEET_H}\n{}", checks_text())).unwrap();
}
