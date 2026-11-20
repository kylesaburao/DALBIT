//! `plan approaches` against `plans/npc_approaches.py`'s stdout (the oracle, `tests/fixtures/approaches.out`, written
//! by running the frozen Python from the repository's top: `python3 plans/npc_approaches.py | sed '1s/(\/[^)]*)/(<plan file>)/' >
//! tools/rs/plan/tests/fixtures/approaches.out`): the whole text, byte for byte. The first line names the plan file by
//! [`PATH_HOLE`] in the oracle (the checkout's absolute path, which the Python prints, is replaced after the run), and
//! the test holds the port's path the same way and compares every other line as it is.
//! Run: `cargo test -p plan --test approaches` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use plan::approaches::{DEFAULT_LABEL, plan_path, survey};
use plan::build::floors;

/// The Python's stdout.
const ORACLE: &str = include_str!("fixtures/approaches.out");
/// What stands for the checkout's path on the first line.
const PATH_HOLE: &str = "<plan file>";

/// `text` with the parenthesised path on its first line replaced by [`PATH_HOLE`].
fn path_held(text: &str) -> String {
    let (first, rest) = text.split_once('\n').unwrap();
    let open = first.rfind('(').unwrap();
    format!("{}({PATH_HOLE})\n{rest}", &first[..open])
}

/// The port's text, with the path held.
fn ours() -> String {
    path_held(&survey(&floors().registry, DEFAULT_LABEL, &plan_path()))
}

#[test]
fn every_line_is_the_pythons() {
    let ours = ours();
    let ours: Vec<&str> = ours.lines().collect();
    let theirs = path_held(ORACLE);
    let theirs: Vec<&str> = theirs.lines().collect();
    for (i, (a, b)) in ours.iter().zip(&theirs).enumerate() {
        assert_eq!(a, b, "line {} differs", i + 1);
    }
    assert_eq!(ours.len(), theirs.len(), "line counts differ");
}

#[test]
fn the_text_is_the_pythons_byte_for_byte() {
    assert_eq!(ours(), path_held(ORACLE));
}
