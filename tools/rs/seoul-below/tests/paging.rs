//! The Below pages' reassembly when counts change, and the section's `PartEstimate`.
//!
//! - `put_rows_at` moves each page's Parts count by the differences of the blocks that start on it: re-paging the
//!   committed rows (one page a row longer, another a row shorter) keeps every decoded row, and moves the counts and
//!   the headers' ranges; differences that don't add up to the rows are an error.
//! - The oracle for `PartEstimate`: on the Python's last Below pages (`PYTHON_PAGES`, read from git), the estimate's
//!   rooms and corridors recomputed from the records are the committed figures, and so is the total; on the committed
//!   pages the corridors still are.
//!
//! Run: `cargo test -p seoul-below --test paging`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};
use std::process::Command;

use luaupage::{Map, Value, parse_page};
use seoul_below::node::PAGES_DIR;
use seoul_below::pages::Pages;
use seoul_below::pages::estimate::{self, PART_ESTIMATE};
use seoul_core::assemble::headers::thousands;

/// The commit whose Below pages are the Python's last (the towerfix2 regeneration), and the section module's path.
const PYTHON_PAGES: &str = "5f404cdc9:studio/context/SeoulPlanBelow.luau";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// An estimate entry.
fn entry(section: &Map, kind: &str) -> i64 {
    match section
        .get(PART_ESTIMATE)
        .and_then(Value::as_map)
        .and_then(|m| m.get(kind))
    {
        // as: a whole number on the page.
        Some(Value::Number(n)) => n.value() as i64,
        other => panic!("{kind}: {other:?}"),
    }
}

#[test]
fn re_paging_keeps_the_rows_and_moves_the_counts() {
    let mut pages = Pages::read(&repo().join(PAGES_DIR)).unwrap();
    let rows = pages.decode().unwrap().rows;
    let before = pages.parts_counts().unwrap();
    let last = before.len() - 1;
    pages.put_rows_at(&rows, &[(1, 1), (rows.parts.len(), -1)]).unwrap();
    let mut want = before.clone();
    want[0] += 1;
    want[last] -= 1;
    assert_eq!(pages.parts_counts().unwrap(), want);
    assert_eq!(pages.decode().unwrap().rows, rows);
    let second = pages.texts().unwrap()[2].1.clone();
    let first = before[0] + 2;
    assert!(
        second.contains(&format!("Parts rows {} to", thousands(first))),
        "the second page's header starts at row {first}"
    );
    assert!(pages.put_rows_at(&rows, &[(1, 1)]).is_err());
}

#[test]
fn the_estimate_recomputes_the_python_figures() {
    let out = Command::new("git")
        .arg("-C")
        .arg(repo())
        .args(["show", PYTHON_PAGES])
        .output()
        .unwrap();
    assert!(out.status.success(), "git show {PYTHON_PAGES}");
    let page = parse_page(&String::from_utf8(out.stdout).unwrap()).unwrap();
    let mut section = page.ret.as_map().unwrap().clone();
    let est = estimate::of(&section).unwrap();
    assert_eq!(est.rooms, entry(&section, "rooms"));
    assert_eq!(est.corridors, entry(&section, "corridors"));
    let total = entry(&section, "total");
    estimate::refresh(&mut section).unwrap();
    assert_eq!(entry(&section, "total"), total);
}

#[test]
fn the_committed_corridors_estimate_holds() {
    let mut pages = Pages::read(&repo().join(PAGES_DIR)).unwrap();
    let section = pages.section_mut().unwrap();
    let est = estimate::of(section).unwrap();
    assert_eq!(est.corridors, entry(section, "corridors"));
    println!(
        "rooms on the committed pages: {} (the table holds {})",
        est.rooms,
        entry(section, "rooms")
    );
}
