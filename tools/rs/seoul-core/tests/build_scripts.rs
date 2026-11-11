//! Every build script of b5's crates reads its crate's folder when it runs ([`cache::MANIFEST_DIR_VAR`] through
//! `std::env::var`), never through `env!`, which bakes in the folder of whichever checkout compiled it: a target dir
//! shared by several checkouts reuses one compiled script for all of them.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::PathBuf;

use cache::MANIFEST_DIR_VAR;

/// A crate's build script, in its folder.
const BUILD_SCRIPT: &str = "build.rs";

/// The crates checked: b5's, by folder. b4's crates join this list once their fixes land; the gate's build script is
/// the user's to change.
const CRATES: [&str; 21] = [
    "checks",
    "datum",
    "geom",
    "graph",
    "keepout",
    "kit",
    "luaupage",
    "planar",
    "plandiff",
    "poly",
    "pyrandom",
    "pysource",
    "seoul",
    "seoul-core",
    "seoul-production",
    "seoul-roof",
    "seoul-roofshell",
    "seoul-stadium",
    "seoul-towerkit",
    "seoul-towers",
    "spatial",
];

#[test]
fn no_build_script_bakes_in_its_folder() {
    let baked = format!("env!(\"{MANIFEST_DIR_VAR}\")");
    let here = PathBuf::from(std::env::var(MANIFEST_DIR_VAR).unwrap());
    let workspace = here.parent().unwrap();
    let mut scripts = 0;
    for krate in CRATES {
        let folder = workspace.join(krate);
        assert!(folder.is_dir(), "{krate} is a workspace crate");
        let script = folder.join(BUILD_SCRIPT);
        if !script.is_file() {
            continue;
        }
        scripts += 1;
        let text = fs::read_to_string(&script).unwrap();
        assert!(!text.contains(&baked), "{} uses {baked}", script.display());
    }
    assert!(scripts > 0, "the listed crates have build scripts");
}
