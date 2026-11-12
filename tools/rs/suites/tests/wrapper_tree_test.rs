//! The wrapper in `tools/rs/bin` whose `CRATE=` line names this test's crate runs the build of its own checkout and
//! clears the folders of checkouts that are gone. Two fixture checkouts, A and B, each a git repo with a `tools/rs`
//! workspace whose library crate `marker` holds the checkout's name and whose crate of this test's name prints it from
//! the wrapper's binary, both written before any build, share one private target folder (`CARGO_TARGET_DIR`).
//!
//! - `each_checkout_runs_its_own_build`: running the real wrapper in A, B, A, B, each run prints its own checkout's
//!   name and nothing on stderr. It catches a shared cargo target: cargo's unit for a workspace crate is the same in
//!   every checkout of the workspace and is fresh by file times, so B's first run finds A's build fresh (B's files are
//!   older than it) and prints A. The marker sits in a library so a fix that only picks another path for the binary
//!   still fails. It also catches a build folder whose path rustc's strip can't take, which prints a warning on every
//!   run that callers reading the wrapper's output with its stderr (`tools/land.sh`) take for its first line.
//! - `a_vanished_checkouts_folder_goes`: after B's checkout is removed, a run in A removes B's folder in the wrapper's
//!   trees folder and keeps A's and a folder not named by a path. It catches folders piling up for every removed
//!   worktree (each mjob job adds one), and a cleanup that reaches past checkout folders.
//!
//! The whichsuites crate runs this file too, for its own wrapper.
//! Run: cargo test -p suites --test wrapper_tree_test (or -p whichsuites)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

/// The wrappers' folder, beside the crates in the workspace.
const WRAPPERS_DIR: &str = "bin";
/// A wrapper's lines naming the crate it builds, its binary, its trees folder and the mark that stands for `/` in a
/// checkout folder's name.
const CRATE_KEY: &str = "CRATE=";
const BIN_KEY: &str = "BIN_NAME=";
const TREES_KEY: &str = "TREES_DIR=";
const MARK_KEY: &str = "PATH_MARK=";
/// The fixture's library crate, which holds the checkout's name.
const MARKER: &str = "marker";
/// The fixture checkouts, in the order of the first runs: B's first run is the one a shared target gets wrong.
const TREES: [&str; 2] = ["A", "B"];
/// Copied from the real workspace so the fixture builds with the pinned toolchain.
const TOOLCHAIN_FILE: &str = "rust-toolchain.toml";
/// A folder in the trees folder that no checkout path names: the cleanup leaves it.
const STRAY: &str = "stray";

/// The wrapper under test, read from its own lines.
struct Wrapper {
    file: String,
    bin: String,
    trees: String,
    mark: String,
}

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

/// The wrapper whose `CRATE=` names this test's crate.
fn wrapper() -> Wrapper {
    let krate = env!("CARGO_PKG_NAME");
    let dir = workspace().join(WRAPPERS_DIR);
    for entry in fs::read_dir(&dir).unwrap() {
        let path = entry.unwrap().path();
        let Ok(text) = fs::read_to_string(&path) else { continue };
        if value(&text, CRATE_KEY).as_deref() == Some(krate) {
            let named = |key: &str| value(&text, key).unwrap_or_else(|| panic!("{} has no {key} line", path.display()));
            return Wrapper {
                file: path.file_name().unwrap().to_string_lossy().into_owned(),
                bin: named(BIN_KEY),
                trees: named(TREES_KEY),
                mark: named(MARK_KEY),
            };
        }
    }
    panic!("no wrapper in {} names crate {krate}", dir.display());
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

/// Writes checkout `name` under `root`: a git repo whose `tools/rs` has the marker library, this test's crate with the
/// wrapper's binary, and a copy of the real wrapper.
fn checkout(root: &Path, name: &str, wrapper: &Wrapper) -> PathBuf {
    let krate = env!("CARGO_PKG_NAME");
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
            "[package]\nname = \"{krate}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n\n[[bin]]\nname = \"{}\"\n\
             path = \"src/main.rs\"\n\n[dependencies]\n{MARKER} = {{ path = \"../{MARKER}\" }}\n",
            wrapper.bin
        ),
    );
    write(
        &rs.join(krate).join("src/main.rs"),
        &format!("fn main() {{\n    println!(\"{{}}\", {MARKER}::TREE);\n}}\n"),
    );
    write(
        &rs.join(WRAPPERS_DIR).join(&wrapper.file),
        &fs::read_to_string(workspace().join(WRAPPERS_DIR).join(&wrapper.file)).unwrap(),
    );
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    top
}

/// A fresh fixture for `test`: its root, the shared target in it, and checkouts A and B.
fn fixture(test: &str, wrapper: &Wrapper) -> (PathBuf, PathBuf, Vec<PathBuf>) {
    let root = std::env::temp_dir().join(format!(
        "wrapper-tree-{}-{test}-{}",
        env!("CARGO_PKG_NAME"),
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&root);
    let tops = TREES.iter().map(|name| checkout(&root, name, wrapper)).collect();
    let target = root.join("target");
    (root, target, tops)
}

/// Runs the wrapper's copy in checkout `top` with `target` as the shared folder; it must succeed.
fn run(wrapper: &Wrapper, top: &Path, target: &Path) -> Output {
    let out = Command::new("zsh")
        .arg(top.join("tools/rs").join(WRAPPERS_DIR).join(&wrapper.file))
        .current_dir(top)
        .env("CARGO_TARGET_DIR", target)
        .output()
        .unwrap();
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        out.status.success(),
        "{} in {} failed: {stderr}",
        wrapper.file,
        top.display()
    );
    out
}

/// Checkout `top`'s folder in the wrapper's trees folder: its path as git gives it, with the mark for each `/`.
fn tree_folder(wrapper: &Wrapper, target: &Path, top: &Path) -> PathBuf {
    let path = fs::canonicalize(top).unwrap();
    target
        .join(&wrapper.trees)
        .join(path.to_string_lossy().replace('/', &wrapper.mark))
}

#[test]
fn each_checkout_runs_its_own_build() {
    let wrapper = wrapper();
    let (root, target, tops) = fixture("own", &wrapper);
    for round in 1..=2 {
        for (name, top) in TREES.iter().zip(&tops) {
            let out = run(&wrapper, top, &target);
            let printed = String::from_utf8_lossy(&out.stdout);
            let file = &wrapper.file;
            assert_eq!(
                printed.trim(),
                *name,
                "{file} in checkout {name} (run {round}) ran another checkout's build"
            );
            let stderr = String::from_utf8_lossy(&out.stderr);
            assert!(
                stderr.is_empty(),
                "{file} in checkout {name} (run {round}) wrote to stderr: {stderr}"
            );
        }
    }
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn a_vanished_checkouts_folder_goes() {
    let wrapper = wrapper();
    let (root, target, tops) = fixture("gone", &wrapper);
    for top in &tops {
        run(&wrapper, top, &target);
    }
    let folders: Vec<PathBuf> = tops.iter().map(|top| tree_folder(&wrapper, &target, top)).collect();
    for folder in &folders {
        assert!(folder.is_dir(), "no checkout folder {}", folder.display());
    }
    let stray = target.join(&wrapper.trees).join(STRAY);
    fs::create_dir_all(&stray).unwrap();
    fs::remove_dir_all(&tops[1]).unwrap();
    run(&wrapper, &tops[0], &target);
    assert!(
        !folders[1].exists(),
        "{} kept the folder of removed checkout B",
        wrapper.file
    );
    assert!(folders[0].is_dir(), "{} removed live checkout A's folder", wrapper.file);
    assert!(
        stray.is_dir(),
        "{} removed a folder no checkout path names",
        wrapper.file
    );
    let _ = fs::remove_dir_all(&root);
}
