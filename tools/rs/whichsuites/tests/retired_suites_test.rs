//! The retired Python Seoul suites stay gone (docs/ops/rules.md "Tooling is Rust": "Retire and delete"): the repo's tree,
//! listed as discovery lists it (tracked files, and untracked ones not ignored), holds no file under RETIRED_PREFIX but
//! the Luau suites, the Rust generators' check suites and the shared files KEPT names. The failure names each path found.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test retired_suites_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use whichsuites::closures::Repo;

/// The retired suites' folder and name prefix.
const RETIRED_PREFIX: &str = "studio/context/tests/seoul_";
/// The files under RETIRED_PREFIX that stay: the Luau Seoul suites, the Rust generators' check suites, and the shared
/// files with what reads them.
const KEPT: [(&str, &str); 18] = [
    ("studio/context/tests/seoul_below.luau", "a Luau suite"),
    ("studio/context/tests/seoul_build5o.luau", "a Luau suite"),
    ("studio/context/tests/seoul_core.luau", "a Luau suite"),
    ("studio/context/tests/seoul_fingerprint.luau", "a Luau suite"),
    ("studio/context/tests/seoul_graft.luau", "a Luau suite"),
    ("studio/context/tests/seoul_patch.luau", "a Luau suite"),
    ("studio/context/tests/seoul_production.luau", "a Luau suite"),
    ("studio/context/tests/seoul_production_real.luau", "a Luau suite"),
    ("studio/context/tests/seoul_production_sound.luau", "a Luau suite"),
    ("studio/context/tests/seoul_rows.luau", "a Luau suite"),
    ("studio/context/tests/seoul_show.luau", "a Luau suite"),
    ("studio/context/tests/seoul_site.luau", "a Luau suite"),
    ("studio/context/tests/seoul_stadium.luau", "a Luau suite"),
    ("studio/context/tests/seoul_swap.luau", "a Luau suite"),
    (
        "studio/context/tests/seoul_towers_check.sh",
        "the Rust towers generator's --check (tools/rs/seoul-facades)",
    ),
    (
        "studio/context/tests/seoul_mock.luau",
        "the Luau Seoul suites' and the club suites' mock (StadiumRenderKit, eclipse_lasers, show/laser_fan, \
         show/stadium_blasts, show/stadium_lights)",
    ),
    (
        "studio/context/tests/seoul_patch_real.luau",
        "the real-section builder seoul_patch.luau and seoul_fingerprint.luau require",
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
