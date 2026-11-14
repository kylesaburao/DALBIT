//! The dependency closure (generate.py `dependency_paths`' walk) on a small fixture tree:
//! - `the_walk_follows_relative_requires`: a root's string requires reach `.luau`, `.lua` and `init.luau` modules,
//!   transitively and through `..`; a require naming no file is skipped, and so is one into a generated sink; the
//!   result is sorted by repo-relative path;
//! - `a_missing_root_fails`: a root that isn't a file is `missing preparation dependency: <relative path>`.
//!
//! Run: cargo test -p numerics --test deps_walk
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

use numerics::deps::walk;

/// An empty folder for the test `name`, under cargo's temp folder for this crate's tests.
fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("numerics-deps").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    fs::canonicalize(dir).unwrap()
}

fn write(repo: &Path, rel: &str, text: &str) {
    let path = repo.join(rel);
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

#[test]
fn the_walk_follows_relative_requires() {
    let repo = test_dir("walk");
    write(
        &repo,
        "s/client/A.luau",
        "local B = require(\"./B\")\nlocal I = require( '../client/Gen/Index' )\nlocal M = require(\"./Missing\")\n",
    );
    write(&repo, "s/client/B.luau", "return require(\"./C\")\n");
    write(&repo, "s/client/C/init.luau", "return require('../../shared/D')\n");
    write(
        &repo,
        "s/shared/D.lua",
        "return require(\"./A\") -- shared/A.luau, not client's\n",
    );
    write(&repo, "s/shared/A.luau", "return 1\n");
    write(&repo, "s/client/Gen/Index.luau", "return require(\"./Other\")\n");
    write(&repo, "s/client/Gen/Other.luau", "return 1\n");
    write(&repo, "tool.py", "# require(\"./B\") names a module beside the tool\n");
    write(&repo, "B.luau", "return 1\n");
    let roots = BTreeSet::from([repo.join("s/client/A.luau"), repo.join("tool.py")]);
    let sinks = [repo.join("s/client/Gen")];
    let found: Vec<String> = walk(&repo, roots, &sinks)
        .unwrap()
        .into_iter()
        .map(|(rel, _)| rel)
        .collect();
    assert_eq!(
        found,
        [
            "B.luau",
            "s/client/A.luau",
            "s/client/B.luau",
            "s/client/C/init.luau",
            "s/shared/A.luau",
            "s/shared/D.lua",
            "tool.py",
        ]
    );
}

#[test]
fn a_missing_root_fails() {
    let repo = test_dir("missing");
    let roots = BTreeSet::from([repo.join("s/none.luau")]);
    let error = walk(&repo, roots, &[]).unwrap_err();
    assert_eq!(error.to_string(), "missing preparation dependency: s/none.luau");
}
