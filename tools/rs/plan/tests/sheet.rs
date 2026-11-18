//! The plan sheet's drawing against the committed `plans/sky-junction-c3.svg` (proven byte for byte equal to
//! render_plan.py's output at the switch to this tool; a layout change re-renders it with `tools/rs/bin/plan render`):
//! the elements `main_plan(v1)` and `lower_plan(v2, sec_y)` emit are the contiguous runs of the sheet's lines between
//! the header and the floor's caption (`build()` writes each element on its own line).
//! Run: `cargo test -p plan --test sheet` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use plan::build::{floors, page};
use plan::consts::BRASS;
use plan::draw::restrooms::{lower_plan, main_plan};
use plan::registry::Registry;
use plan::stext;
use plan::svg::View;

/// The sheet, relative to the repository's top.
const SHEET: &str = "plans/sky-junction-c3.svg";
/// The header's last element: the title block's last line of text.
const HEADER_END: &str = ">Quiet future";
/// The main floor's caption number, the first element after `main_plan`'s.
const MAIN_CAPTION: &str = ">01</text>";
/// The lower floor's caption number.
const LOWER_CAPTION: &str = ">02</text>";
/// The lower plan's first element: its slab (the lower view's origin, the plate's size at its scale).
const LOWER_FIRST: &str = "x=\"1450.00\" y=\"250.00\" width=\"660.00\" height=\"660.00\"";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

fn sheet() -> String {
    std::fs::read_to_string(repo().join(SHEET)).unwrap()
}

/// Asserts `ours` equals `theirs` line for line, naming the first difference.
fn same(what: &str, ours: &[String], theirs: &[&str]) {
    for (i, (a, b)) in ours.iter().zip(theirs).enumerate() {
        assert_eq!(a, b, "{what}: element {i} differs");
    }
    assert_eq!(ours.len(), theirs.len(), "{what}: element counts differ");
}

fn position(lines: &[&str], needle: &str) -> usize {
    lines.iter().position(|l| l.contains(needle)).unwrap()
}

#[test]
fn the_main_floor_matches_the_sheet() {
    let sheet = sheet();
    let lines: Vec<&str> = sheet.lines().collect();
    let start = position(&lines, HEADER_END) + 1;
    let end = position(&lines, MAIN_CAPTION);
    let mut reg = Registry::new();
    let (out, _) = main_plan(&mut reg, &View::new(150, 290, 4.5));
    same("main floor", &out, &lines[start..end]);
}

#[test]
fn the_lower_floor_matches_the_sheet() {
    let sheet = sheet();
    let lines: Vec<&str> = sheet.lines().collect();
    let start = position(&lines, LOWER_FIRST);
    let end = position(&lines, LOWER_CAPTION);
    let mut reg = Registry::new();
    let (_, sec_y) = main_plan(&mut reg, &View::new(150, 290, 4.5));
    let out = lower_plan(&mut reg, &View::new(1450, 250, 2.75), sec_y);
    same("lower floor", &out, &lines[start..end]);
}

#[test]
fn the_sheets_floor_number_is_stext() {
    let sheet = sheet();
    let lines: Vec<&str> = sheet.lines().collect();
    let theirs = lines[position(&lines, MAIN_CAPTION)];
    assert_eq!(stext!(150, 1430, "01", size = 26, weight = 700, fill = BRASS), theirs);
}

/// Names the first differing byte of the page against the sheet, with the line it falls on.
fn first_difference(ours: &str, theirs: &str) -> String {
    let at = ours
        .bytes()
        .zip(theirs.bytes())
        .position(|(a, b)| a != b)
        .unwrap_or(ours.len().min(theirs.len()));
    let line = theirs[..at].matches('\n').count() + 1;
    let from = ours.floor_char_boundary(at.saturating_sub(60));
    let to = ours.ceil_char_boundary((at + 60).min(ours.len()));
    let tfrom = theirs.floor_char_boundary(at.saturating_sub(60));
    let tto = theirs.ceil_char_boundary((at + 60).min(theirs.len()));
    format!(
        "byte {at}, line {line}\n  ours:   {}\n  sheet:  {}",
        &ours[from..to],
        &theirs[tfrom..tto]
    )
}

#[test]
fn the_whole_page_is_the_sheet_byte_for_byte() {
    let theirs = sheet();
    let ours = page(&floors());
    assert!(
        ours == theirs,
        "the page differs from the sheet at {}",
        first_difference(&ours, &theirs)
    );
}
