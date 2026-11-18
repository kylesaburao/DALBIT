//! `plan approaches` against `plans/npc_approaches.py`'s stdout (the oracle, `tests/fixtures/approaches.out`, written
//! by running the frozen Python from the repository's top: `python3 plans/npc_approaches.py >
//! tools/rs/plan/tests/fixtures/approaches.out`): the whole text, byte for byte. The first line names the plan file by
//! the absolute path of the checkout the Python ran in, so the oracle is captured in the checkout that runs this test.
//! Run: `cargo test -p plan --test approaches` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use plan::approaches::{DEFAULT_LABEL, plan_path, survey};
use plan::build::floors;

/// The Python's stdout.
const ORACLE: &str = include_str!("fixtures/approaches.out");

#[test]
fn every_line_is_the_pythons() {
    let ours = survey(&floors().registry, DEFAULT_LABEL, &plan_path());
    let ours: Vec<&str> = ours.lines().collect();
    let theirs: Vec<&str> = ORACLE.lines().collect();
    for (i, (a, b)) in ours.iter().zip(&theirs).enumerate() {
        assert_eq!(a, b, "line {} differs", i + 1);
    }
    assert_eq!(ours.len(), theirs.len(), "line counts differ");
}

#[test]
fn the_text_is_the_pythons_byte_for_byte() {
    assert_eq!(survey(&floors().registry, DEFAULT_LABEL, &plan_path()), ORACLE);
}
