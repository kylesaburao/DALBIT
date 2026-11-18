//! The build script hashes the sources of the checkout being built, whichever checkout compiled it. Two copies of the
//! workspace build into one private target folder, as every worktree shares one: Cargo reuses the script compiled
//! for copy A when copy B builds, so a crate folder baked into the script at compile time would make B's `CODE_HASH`
//! A's (a stale cache key) and fail B's build once A is removed. Each build is `cargo check` of the suites crate,
//! offline and locked, in a target folder under the temp folder, never the machine's shared one.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::Command;

use whichsuites::consts::KIT_MODULES_FILE;

/// What precedes the hash in the build-script-executed message's `env` list.
const HASH_ENTRY: &str = "[\"CODE_HASH\",\"";
/// The source file each change edits, relative to a copy's workspace folder.
const EDITED: &str = "suites/src/lib.rs";
/// Cargo's default build folder in the workspace, which the copies leave out.
const BUILD_FOLDER: &str = "target";

/// A copy of the workspace (the folder above this crate's, read when the test runs, as the test binary is shared
/// across checkouts too) at `<base>/<name>/tools/rs`, without its own build folder, and Kit's module list at its path
/// under `<base>/<name>`, which the kit crate's build script reads.
fn copy_workspace(base: &Path, name: &str) -> PathBuf {
    let manifest = PathBuf::from(std::env::var_os("CARGO_MANIFEST_DIR").unwrap());
    let workspace = manifest.parent().unwrap();
    let tools = workspace.parent().unwrap();
    let copy = base
        .join(name)
        .join(tools.file_name().unwrap())
        .join(workspace.file_name().unwrap());
    copy_tree(workspace, &copy, true);
    let list = base.join(name).join(KIT_MODULES_FILE);
    fs::create_dir_all(list.parent().unwrap()).unwrap();
    fs::copy(tools.parent().unwrap().join(KIT_MODULES_FILE), list).unwrap();
    copy
}

/// Copies `from` into `to`, leaving out the top folder's `target` (Cargo's default build folder) when `top`.
fn copy_tree(from: &Path, to: &Path, top: bool) {
    fs::create_dir_all(to).unwrap();
    for entry in fs::read_dir(from).unwrap() {
        let entry = entry.unwrap();
        let path = entry.path();
        if top && entry.file_name() == BUILD_FOLDER {
            continue;
        }
        if entry.file_type().unwrap().is_dir() {
            copy_tree(&path, &to.join(entry.file_name()), false);
        } else {
            fs::copy(&path, to.join(entry.file_name())).unwrap();
        }
    }
}

/// Appends a comment line to the edited source, so the hashed sources change and their time is newer than any build.
fn edit(workspace: &Path, mark: &str) {
    let mut file = OpenOptions::new().append(true).open(workspace.join(EDITED)).unwrap();
    writeln!(file, "// {mark}").unwrap();
}

/// Checks the suites crate of `workspace` into `target` and returns the `CODE_HASH` its build script gave.
fn code_hash(workspace: &Path, target: &Path) -> String {
    let cargo = std::env::var_os("CARGO").unwrap();
    let out = Command::new(cargo)
        .args([
            "check",
            "-q",
            "--offline",
            "--locked",
            "-p",
            "suites",
            "--message-format=json",
        ])
        .env("CARGO_TARGET_DIR", target)
        .current_dir(workspace)
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "cargo check in {} failed: {}",
        workspace.display(),
        String::from_utf8_lossy(&out.stderr)
    );
    let stdout = String::from_utf8_lossy(&out.stdout);
    let hashes: Vec<&str> = stdout
        .lines()
        .filter(|line| line.contains("\"build-script-executed\""))
        .filter_map(|line| line.split_once(HASH_ENTRY))
        .filter_map(|(_, rest)| rest.split_once('"'))
        .map(|(hash, _)| hash)
        .collect();
    assert_eq!(hashes.len(), 1, "one CODE_HASH from {}", workspace.display());
    hashes[0].to_owned()
}

#[test]
fn the_build_script_hashes_the_checkout_being_built() {
    let base = std::env::temp_dir().join(format!("suites-build-script-{}", std::process::id()));
    let _ = fs::remove_dir_all(&base);
    let target = base.join("target");
    let a = copy_workspace(&base, "a");
    let b = copy_workspace(&base, "b");

    let hash_a = code_hash(&a, &target);
    edit(&b, "b");
    let hash_b = code_hash(&b, &target);
    assert_ne!(hash_b, hash_a, "B's CODE_HASH is A's: the script hashed A's sources");

    fs::remove_dir_all(base.join("a")).unwrap();
    edit(&b, "b again");
    let hash_b_again = code_hash(&b, &target);
    assert_ne!(hash_b_again, hash_b, "B's second change didn't move its CODE_HASH");

    fs::remove_dir_all(&base).unwrap();
}
