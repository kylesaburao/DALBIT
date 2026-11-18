//! The show inputs' comparison (`check::first_stale_input`) on a small fixture tree:
//! - `only_the_show_inputs_are_compared`: a show data file whose saved digest is its raw or comment-blind digest is
//!   current, a stale digest on any other dependency is ignored, and a code change to a show data file names it;
//! - `a_show_input_missing_from_the_manifest_is_stale`: a listed file with no saved digest names it.
//!
//! Run: cargo test -p numerics --test show_inputs
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use serde_json::json;

use numerics::check::first_stale_input;
use numerics::deps::{blind_digest, raw_digest};
use numerics::names::SHOW_INPUTS;

/// The show data file of the fixture.
const SHOW: &str = "s/Show/TrackData.luau";
/// A dependency that isn't a show input.
const OTHER: &str = "s/tool.py";
const SOURCE: &str = "-- the tracks\nreturn { tempo = 128 }\n";

/// A fixture tree for the test `name`: the list naming SHOW, and SHOW with SOURCE.
fn fixture(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("numerics-show-inputs")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    for (rel, text) in [
        (SHOW_INPUTS, format!("# show data\n{SHOW}\n")),
        (SHOW, SOURCE.to_owned()),
    ] {
        let path = dir.join(rel);
        fs::create_dir_all(path.parent().unwrap()).unwrap();
        fs::write(path, text).unwrap();
    }
    dir
}

#[test]
fn only_the_show_inputs_are_compared() {
    let repo = fixture("compared");
    let bytes = SOURCE.as_bytes();
    for saved in [raw_digest(SHOW, bytes), blind_digest(SHOW, bytes)] {
        let manifest = json!({"dependencies": {SHOW: saved, OTHER: "stale"}});
        assert_eq!(first_stale_input(&repo, &manifest).unwrap(), None);
    }
    let blind = json!({"dependencies": {SHOW: blind_digest(SHOW, bytes)}});
    fs::write(repo.join(SHOW), "return { tempo = 128 } -- a note\n").unwrap();
    assert_eq!(first_stale_input(&repo, &blind).unwrap(), None);
    fs::write(repo.join(SHOW), "return { tempo = 130 }\n").unwrap();
    assert_eq!(first_stale_input(&repo, &blind).unwrap(), Some(SHOW.to_owned()));
}

#[test]
fn a_show_input_missing_from_the_manifest_is_stale() {
    let repo = fixture("missing");
    let manifest = json!({"dependencies": {OTHER: "any"}});
    assert_eq!(first_stale_input(&repo, &manifest).unwrap(), Some(SHOW.to_owned()));
}
