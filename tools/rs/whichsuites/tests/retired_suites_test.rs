//! The retired Python Seoul suites stay gone (docs/ops/rules.md "Tooling is Rust": "Retire and delete"), and so do the
//! Luau Seoul suites (the test budget, docs/DECISIONS.md "Budget + delete the heavy kinds"): the repo's tree, listed as
//! discovery lists it (tracked files, and untracked ones not ignored), holds no file under RETIRED_PREFIX but the shared
//! files and the one Luau suite KEPT names. The failure names each path found.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test retired_suites_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use whichsuites::closures::Repo;

/// The retired suites' folder and name prefix.
const RETIRED_PREFIX: &str = "studio/context/tests/seoul_";
/// The files under RETIRED_PREFIX that stay: the graft suite, the club suites' mock and the snippet a generator prints.
const KEPT: [(&str, &str); 3] = [
    ("studio/context/tests/seoul_graft.luau", "a Luau suite"),
    (
        "studio/context/tests/seoul_mock.luau",
        "the club suites' mock (eclipse_lasers, show/laser_fan, show/stadium_blasts, show/stadium_lights)",
    ),
    (
        "studio/context/tests/seoul_scratch_build.luau",
        "the snippet studio/context/seoul_scratch.py prints",
    ),
];

#[test]
fn no_retired_seoul_suite_is_in_the_tree() {
    let root = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let repo = Repo::open(&root).unwrap();
    let back: Vec<&str> = repo
        .files
        .iter()
        .map(String::as_str)
        .filter(|path| path.starts_with(RETIRED_PREFIX) && !KEPT.iter().any(|(kept, _)| kept == path))
        .collect();
    assert!(
        back.is_empty(),
        "retired suites are back in the tree (docs/ops/rules.md \"Tooling is Rust\"): {}",
        back.join(", ")
    );
}
