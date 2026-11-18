//! `plan approaches` against the golden `tests/fixtures/approaches.out`: the whole text, byte for byte. The golden was
//! proven byte for byte equal to `plans/npc_approaches.py`'s stdout at the switch to this tool; it is now rewritten from
//! this crate, so a layout change that moves a line fails these tests until it is blessed and its diff reviewed:
//! `cargo test -p plan --test approaches -- --ignored bless` from `tools/rs`. The first line names the plan file by
//! the absolute path of the checkout the tool runs in, so the golden holds [`PATH_HOLE`] there and the comparison
//! replaces the path the same way.
//! Run: `cargo test -p plan --test approaches` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use plan::approaches::{DEFAULT_LABEL, plan_path, survey};
use plan::build::floors;

/// The golden, relative to this crate.
const GOLDEN_FILE: &str = "tests/fixtures/approaches.out";
/// The golden.
const GOLDEN: &str = include_str!("fixtures/approaches.out");
/// What stands for the checkout's path on the first line.
const PATH_HOLE: &str = "<plan file>";

/// `text` with the parenthesised path on its first line replaced by [`PATH_HOLE`].
fn path_held(text: &str) -> String {
    let (first, rest) = text.split_once('\n').unwrap();
    let open = first.rfind('(').unwrap();
    format!("{}({PATH_HOLE})\n{rest}", &first[..open])
}

/// The survey's text, with the path held.
fn ours() -> String {
    path_held(&survey(&floors().registry, DEFAULT_LABEL, &plan_path()))
}

#[test]
fn every_line_is_the_golden() {
    let ours = ours();
    let ours: Vec<&str> = ours.lines().collect();
    let theirs = path_held(GOLDEN);
    let theirs: Vec<&str> = theirs.lines().collect();
    for (i, (a, b)) in ours.iter().zip(&theirs).enumerate() {
        assert_eq!(a, b, "line {} differs", i + 1);
    }
    assert_eq!(ours.len(), theirs.len(), "line counts differ");
}

#[test]
fn the_text_is_the_golden_byte_for_byte() {
    assert_eq!(ours(), path_held(GOLDEN));
}

#[test]
fn the_header_path_is_absolute_and_needs_no_file() {
    let path = plan_path();
    assert!(Path::new(&path).is_absolute(), "{path}");
    assert!(path.ends_with("/plans/render_plan.py"), "{path}");
}

/// Writes the golden from this crate's survey (the command is in this file's doc).
#[test]
#[ignore = "writes the golden"]
fn bless() {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(GOLDEN_FILE);
    std::fs::write(path, ours()).unwrap();
}
