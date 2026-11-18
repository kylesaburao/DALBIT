//! `plan approaches` against `plans/npc_approaches.py`'s stdout (the oracle, `tests/fixtures/approaches.out`, written
//! by running the frozen Python on this tree's clean state, from the repository's top:
//! `python3 plans/npc_approaches.py > tools/rs/plan/tests/fixtures/approaches.out`): every line after the first,
//! byte for byte. The first line names the plan file by the absolute path of the checkout the Python ran in, so it is
//! held to its label and its path's tail only. Run: `cargo test -p plan --test approaches` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use plan::approaches::{DEFAULT_LABEL, PLAN_PATH, survey};
use plan::build::floors;

/// The Python's stdout.
const ORACLE: &str = include_str!("fixtures/approaches.out");

#[test]
fn the_first_line_is_the_pythons_but_for_the_plan_path() {
    let first = ORACLE.lines().next().expect("the oracle is empty: capture it (the header comment)");
    let head = format!("== NPC approach survey: {DEFAULT_LABEL} (");
    assert!(first.starts_with(&head), "{first}");
    assert!(first.ends_with(&format!("{PLAN_PATH})")), "{first}");
    let ours = survey(&floors().registry, DEFAULT_LABEL);
    let ours_first = ours.lines().next().unwrap();
    assert_eq!(ours_first, format!("{head}{PLAN_PATH})"));
}

#[test]
fn every_other_line_is_the_pythons() {
    let ours = survey(&floors().registry, DEFAULT_LABEL);
    let ours: Vec<&str> = ours.lines().skip(1).collect();
    let theirs: Vec<&str> = ORACLE.lines().skip(1).collect();
    for (i, (a, b)) in ours.iter().zip(&theirs).enumerate() {
        assert_eq!(a, b, "line {} (after the first) differs", i + 1);
    }
    assert_eq!(ours.len(), theirs.len(), "line counts differ");
}

#[test]
fn the_text_ends_in_one_newline_like_the_pythons_last_print() {
    let ours = survey(&floors().registry, DEFAULT_LABEL);
    assert!(ours.ends_with('\n') && !ours.ends_with("\n\n"));
    assert_eq!(ORACLE.ends_with('\n'), ours.ends_with('\n'));
}
