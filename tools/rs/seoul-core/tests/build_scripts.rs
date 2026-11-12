//! Every build script in the workspace reads its crate's folder when it runs ([`cache::MANIFEST_DIR_VAR`] through
//! `std::env::var`), never through `env!`, which bakes in the folder of whichever checkout compiled it: a target dir
//! shared by several checkouts reuses one compiled script for all of them.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::PathBuf;

use cache::{CARGO_TOML, MANIFEST_DIR_VAR};

/// A crate's build script, in its folder.
const BUILD_SCRIPT: &str = "build.rs";

#[test]
fn no_build_script_bakes_in_its_folder() {
    let baked = format!("env!(\"{MANIFEST_DIR_VAR}\")");
    let here = PathBuf::from(std::env::var(MANIFEST_DIR_VAR).unwrap());
    let workspace = here.parent().unwrap();
    let mut crates: Vec<PathBuf> = fs::read_dir(workspace)
        .unwrap()
        .map(|entry| entry.unwrap().path())
        .filter(|folder| folder.join(CARGO_TOML).is_file())
        .collect();
    crates.sort();
    let mut scripts = 0;
    for folder in &crates {
        let script = folder.join(BUILD_SCRIPT);
        if !script.is_file() {
            continue;
        }
        scripts += 1;
        let text = fs::read_to_string(&script).unwrap();
        assert!(!text.contains(&baked), "{} uses {baked}", script.display());
    }
    assert!(scripts > 0, "the workspace's crates have build scripts");
}
