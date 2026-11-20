//! `check.sh` runs the steps checkset's selection names (`Selection::steps`): a copy of `check.sh` and of the wrapper
//! it reads the shared folder from, run as under its hold already (its HELD_MARK set) with a stub `cargo` first on
//! PATH that prints a selection for `cargo run` and records every other call. No cargo or build runs.
//!
//! - `tests_only_runs_fmt_and_test_without_clippy`: a tests-only selection runs `cargo fmt --check -p` and
//!   `cargo test -p`, with no clippy.
//! - `a_crate_change_runs_fmt_clippy_and_test`: a crate selection runs all three, clippy with `-p`.
//! - `nothing_runs_no_cargo_step`: no crate changed runs no cargo step and passes.
//!
//! Run: `cargo test -p checkset --test check_steps` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use checkset::select::Selection;

/// The workspace's check script, and the wrapper it reads the shared folder from, relative to the workspace.
const CHECK: &str = "check.sh";
const WRAPPER: &str = "bin/run_suites";
/// check.sh's line naming the variable it sets on its own run under its hold.
const HELD_KEY: &str = "HELD_MARK=";
/// check.sh's last line on a pass.
const PASS: &str = "check.sh: PASS";
/// The stub's files in the copy's folder: the selection it prints, and its recorded calls.
const SELECTION_FILE: &str = "selection";
const CALLS_FILE: &str = "calls";
/// The stub `cargo`, in a folder in the copy's: prints SELECTION_FILE for `run`, else records its arguments in
/// CALLS_FILE.
fn cargo_stub() -> String {
    format!(
        "#!/bin/zsh\nroot=${{0:A:h:h}}\nif [[ $1 == run ]]; then cat $root/{SELECTION_FILE}; \
         else print -r -- \"$*\" >> $root/{CALLS_FILE}; fi\n"
    )
}
const CRATE: &str = "mstatus";

/// The real workspace, `tools/rs`.
fn workspace() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("..")
}

/// The value after `key` on check.sh's first line that starts with it, up to whitespace or a comment.
fn value(text: &str, key: &str) -> String {
    text.lines()
        .find_map(|line| {
            let rest = line.trim_start().strip_prefix(key)?;
            rest.split(|c: char| c.is_whitespace() || c == '#')
                .next()
                .map(str::to_owned)
        })
        .unwrap_or_else(|| panic!("no {key} line"))
}

/// Runs check.sh's copy under the stub for `selection`: (its stdout, exit code, the stub's recorded calls).
fn run(name: &str, selection: &Selection) -> (String, Option<i32>, Vec<String>) {
    let root = std::env::temp_dir().join(format!("check-steps-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    for file in [CHECK, WRAPPER] {
        let copy = root.join(file);
        fs::create_dir_all(copy.parent().unwrap()).unwrap();
        fs::copy(workspace().join(file), &copy).unwrap();
    }
    let stubs = root.join("stubs");
    fs::create_dir_all(&stubs).unwrap();
    let cargo = stubs.join("cargo");
    fs::write(&cargo, cargo_stub()).unwrap();
    fs::set_permissions(&cargo, fs::Permissions::from_mode(0o755)).unwrap();
    fs::write(root.join(SELECTION_FILE), selection.output()).unwrap();
    let held = value(&fs::read_to_string(workspace().join(CHECK)).unwrap(), HELD_KEY);
    let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
    let out = Command::new("zsh")
        .arg(root.join(CHECK))
        .current_dir(&root)
        .env("PATH", path)
        .env(held, "1")
        .env_remove("CARGO_TARGET_DIR")
        .output()
        .unwrap();
    let calls = fs::read_to_string(root.join(CALLS_FILE))
        .unwrap_or_default()
        .lines()
        .map(str::to_owned)
        .collect();
    let _ = fs::remove_dir_all(&root);
    (
        String::from_utf8_lossy(&out.stdout).into_owned(),
        out.status.code(),
        calls,
    )
}

fn one(name: &str) -> BTreeSet<String> {
    BTreeSet::from([name.to_owned()])
}

#[test]
fn tests_only_runs_fmt_and_test_without_clippy() {
    let selection = Selection::Tests {
        changed: one(CRATE),
        dependents: BTreeSet::new(),
        reaching: BTreeSet::new(),
        files: one("mstatus/tests/render.rs"),
    };
    let (out, code, calls) = run("tests", &selection);
    assert_eq!(code, Some(0), "{out}");
    assert_eq!(
        calls,
        [format!("fmt --check -p {CRATE}"), format!("test -p {CRATE}")],
        "{out}"
    );
    assert_eq!(out.lines().last(), Some(PASS), "{out}");
}

#[test]
fn a_crate_change_runs_fmt_clippy_and_test() {
    let selection = Selection::Crates {
        changed: one(CRATE),
        dependents: BTreeSet::new(),
    };
    let (out, code, calls) = run("crates", &selection);
    assert_eq!(code, Some(0), "{out}");
    assert_eq!(
        calls,
        [
            format!("fmt --check -p {CRATE}"),
            format!("clippy -p {CRATE} --all-targets -- --no-deps -D warnings"),
            format!("test -p {CRATE}"),
        ],
        "{out}"
    );
}

#[test]
fn nothing_runs_no_cargo_step() {
    let (out, code, calls) = run("nothing", &Selection::Nothing);
    assert_eq!(code, Some(0), "{out}");
    assert!(calls.is_empty(), "{calls:?}");
    assert_eq!(out.lines().last(), Some(PASS), "{out}");
}
