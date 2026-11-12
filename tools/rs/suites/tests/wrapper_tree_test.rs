//! The wrapper in `tools/rs/bin` whose `CRATE=` line names this test's crate runs the build of its own checkout. Two
//! fixture checkouts, A and B, each a git repo with a `tools/rs` workspace whose library crate `marker` holds the
//! checkout's name and whose crate of this test's name prints it from the wrapper's binary, both written before any
//! build, share one private target folder (`CARGO_TARGET_DIR`). Running the real wrapper in A, B, A, B, each run must
//! print its own checkout's name and nothing on stderr.
//!
//! The failures it catches: cargo's unit for a workspace crate is the same in every checkout of the workspace and is
//! fresh by file times, so with one cargo target for every checkout B's first run finds A's build fresh (B's files are
//! older than it) and prints A. The marker sits in a library so a fix that only picks another path for the binary
//! still fails. And a build folder whose path rustc's strip can't take prints a warning on every run, which callers
//! that read the wrapper's output with its stderr (`tools/land.sh`) take for its first line. The whichsuites crate
//! runs this file too, for its own wrapper.
//! Run: cargo test -p suites --test wrapper_tree_test (or -p whichsuites)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

/// The wrappers' folder, beside the crates in the workspace.
const WRAPPERS_DIR: &str = "bin";
/// A wrapper's line naming the crate it builds, and its line naming the binary.
const CRATE_KEY: &str = "CRATE=";
const BIN_KEY: &str = "BIN_NAME=";
/// The fixture's library crate, which holds the checkout's name.
const MARKER: &str = "marker";
/// The fixture checkouts, in the order of the first runs: B's first run is the one a shared target gets wrong.
const TREES: [&str; 2] = ["A", "B"];
/// Copied from the real workspace so the fixture builds with the pinned toolchain.
const TOOLCHAIN_FILE: &str = "rust-toolchain.toml";

/// The real workspace, `tools/rs`: the parent of this crate's folder.
fn workspace() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap().to_path_buf()
}

/// The value after `key` on the line that starts with it, up to whitespace or a comment.
fn value(text: &str, key: &str) -> Option<String> {
    text.lines().find_map(|line| {
        let rest = line.trim_start().strip_prefix(key)?;
        rest.split(|c: char| c.is_whitespace() || c == '#')
            .next()
            .map(str::to_owned)
    })
}

/// The wrapper whose `CRATE=` names `krate`: its file name and the binary it runs.
fn wrapper_for(krate: &str) -> (String, String) {
    let dir = workspace().join(WRAPPERS_DIR);
    for entry in fs::read_dir(&dir).unwrap() {
        let path = entry.unwrap().path();
        let Ok(text) = fs::read_to_string(&path) else { continue };
        if value(&text, CRATE_KEY).as_deref() == Some(krate) {
            let bin = value(&text, BIN_KEY).expect("the wrapper names its binary");
            return (path.file_name().unwrap().to_string_lossy().into_owned(), bin);
        }
    }
    panic!("no wrapper in {} names crate {krate}", dir.display());
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

/// Writes checkout `name` under `root`: a git repo whose `tools/rs` has the marker library, crate `krate` with binary
/// `bin`, and a copy of the real wrapper.
fn checkout(root: &Path, name: &str, krate: &str, bin: &str, wrapper: &str) -> PathBuf {
    let top = root.join(name);
    let rs = top.join("tools/rs");
    write(
        &rs.join("Cargo.toml"),
        &format!("[workspace]\nresolver = \"3\"\nmembers = [\"{MARKER}\", \"{krate}\"]\n"),
    );
    fs::copy(workspace().join(TOOLCHAIN_FILE), rs.join(TOOLCHAIN_FILE)).unwrap();
    write(
        &rs.join(MARKER).join("Cargo.toml"),
        &format!("[package]\nname = \"{MARKER}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n"),
    );
    write(
        &rs.join(MARKER).join("src/lib.rs"),
        &format!("pub const TREE: &str = \"{name}\";\n"),
    );
    write(
        &rs.join(krate).join("Cargo.toml"),
        &format!(
            "[package]\nname = \"{krate}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n\n[[bin]]\nname = \"{bin}\"\n\
             path = \"src/main.rs\"\n\n[dependencies]\n{MARKER} = {{ path = \"../{MARKER}\" }}\n"
        ),
    );
    write(
        &rs.join(krate).join("src/main.rs"),
        &format!("fn main() {{\n    println!(\"{{}}\", {MARKER}::TREE);\n}}\n"),
    );
    let wrapped = rs.join(WRAPPERS_DIR).join(wrapper);
    write(
        &wrapped,
        &fs::read_to_string(workspace().join(WRAPPERS_DIR).join(wrapper)).unwrap(),
    );
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    top
}

#[test]
fn each_checkout_runs_its_own_build() {
    let krate = env!("CARGO_PKG_NAME");
    let (wrapper, bin) = wrapper_for(krate);
    let root = std::env::temp_dir().join(format!("wrapper-tree-{krate}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    let tops: Vec<PathBuf> = TREES
        .iter()
        .map(|name| checkout(&root, name, krate, &bin, &wrapper))
        .collect();
    let target = root.join("target");
    for round in 0..2 {
        for (name, top) in TREES.iter().zip(&tops) {
            let out = Command::new("zsh")
                .arg(top.join("tools/rs").join(WRAPPERS_DIR).join(&wrapper))
                .current_dir(top)
                .env("CARGO_TARGET_DIR", &target)
                .output()
                .unwrap();
            let stderr = String::from_utf8_lossy(&out.stderr);
            assert!(out.status.success(), "{wrapper} in checkout {name} failed: {stderr}");
            let printed = String::from_utf8_lossy(&out.stdout);
            assert_eq!(
                printed.trim(),
                *name,
                "{wrapper} in checkout {name} (run {}) ran another checkout's build",
                round + 1
            );
            assert!(
                stderr.is_empty(),
                "{wrapper} in checkout {name} (run {}) wrote to stderr: {stderr}",
                round + 1
            );
        }
    }
    let _ = fs::remove_dir_all(&root);
}
