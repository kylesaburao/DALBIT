//! `plan export` against the committed `studio/build/Plan.luau` (proven byte for byte equal to export_luau.py's output
//! at the switch to this tool): the exported set is Plan.luau's names, and the page, constants and TARGETS block, is
//! byte for byte the committed one. A layout change regenerates Plan.luau (`tools/rs/bin/plan export`), so these tests
//! fail until the committed file is the crate's output.
//! Run: `cargo test -p plan --test parity` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use plan::build::floors;
use plan::export::{self, TARGETS_OPEN};
use plan::exported::exported;

/// Plan.luau, relative to the repository's top.
const PLAN_LUAU: &str = "studio/build/Plan.luau";
/// A constant's line in Plan.luau starts with a tab, its name and this.
const ASSIGN: &str = " = ";
/// The name Plan.luau gives the targets block, not a constant.
const TARGETS: &str = "TARGETS";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

fn committed() -> String {
    std::fs::read_to_string(repo().join(PLAN_LUAU)).unwrap()
}

/// The page's text before its TARGETS block.
fn before_targets(page: &str) -> &str {
    let at = page.find(&format!("\n{TARGETS_OPEN}\n")).unwrap();
    &page[..at]
}

/// The names Plan.luau assigns at the table's top level.
fn committed_names(page: &str) -> BTreeSet<String> {
    page.lines()
        .filter_map(|l| l.strip_prefix('\t'))
        .filter(|l| !l.starts_with('\t'))
        .filter_map(|l| l.split_once(ASSIGN).map(|(n, _)| n))
        .filter(|n| {
            *n != TARGETS
                && n.bytes()
                    .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_')
        })
        .map(str::to_owned)
        .collect()
}

#[test]
fn the_exported_set_is_plan_luaus() {
    let ours: Vec<&str> = exported().iter().map(|(n, _)| *n).collect();
    let unique: BTreeSet<String> = ours.iter().map(|n| (*n).to_owned()).collect();
    assert_eq!(unique.len(), ours.len(), "a name is exported twice");
    let theirs = committed_names(&committed());
    let missing: Vec<_> = theirs.difference(&unique).collect();
    let extra: Vec<_> = unique.difference(&theirs).collect();
    assert!(
        missing.is_empty() && extra.is_empty(),
        "missing {missing:?}; not in Plan.luau {extra:?}"
    );
}

/// The first line where two pages differ, as a failure message.
fn difference(ours: &str, theirs: &str) -> String {
    let first = ours.lines().zip(theirs.lines()).position(|(a, b)| a != b);
    let line = first.unwrap_or_else(|| ours.lines().count().min(theirs.lines().count()));
    format!(
        "first difference at line {}:\n  ours   {:?}\n  theirs {:?}",
        line + 1,
        ours.lines().nth(line),
        theirs.lines().nth(line)
    )
}

#[test]
fn the_constants_block_is_byte_identical() {
    let committed = committed();
    let page = export::page(&exported(), &[]);
    let (ours, theirs) = (before_targets(&page), before_targets(&committed));
    assert!(ours == theirs, "{}", difference(ours, theirs));
}

#[test]
fn the_whole_file_is_byte_identical() {
    let committed = committed();
    let page = export::page(&exported(), &floors().registry.export_targets());
    assert!(page == committed, "{}", difference(&page, &committed));
}

/// The committed sheet.
const SHEET: &str = "plans/sky-junction-c3.svg";

#[test]
fn the_sheet_holds_defs_after_its_svg_tag() {
    let sheet = std::fs::read_to_string(repo().join(SHEET)).unwrap();
    let (tag, rest) = sheet.split_once('>').unwrap();
    assert!(tag.starts_with("<svg"), "{SHEET} doesn't open with its svg tag");
    assert!(
        rest.starts_with(plan::consts::DEFS.as_str()),
        "{SHEET}'s defs aren't DEFS"
    );
}

#[test]
fn the_summary_line_counts_both() {
    let n = exported().len();
    let targets = floors().registry.targets.len();
    assert_eq!(
        export::summary(n, targets, "OUT.luau"),
        format!("{n} constants, {targets} targets -> OUT.luau")
    );
}
