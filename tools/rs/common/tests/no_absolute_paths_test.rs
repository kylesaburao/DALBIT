//! No file of the repo's tree holds an absolute home path (docs/ops/rules.md "No absolute paths", the user, 2026-11-20:
//! "Please generalize the file and folder paths in this repo, as I want to be able to move the folder in the future"):
//! a macOS or Linux home folder, a name and a slash. The tree is what discovery lists (whichsuites' TREE_LISTING) (tracked files, and untracked
//! ones not ignored). The failure names each file and line found. The files allowed to hold one are frozen Python, which
//! no edit may touch (docs/ops/rules.md "Tooling is Rust"): [`ALLOWED`], exactly. Run by studio/gates/tests/
//! no_absolute_paths.sh, which which_suites selects for a change to any file.
//! The tree is listed with git (`ls-files --cached --others --exclude-standard`).
//! Run: tools/rs/check.sh (cargo test -p common --test no_absolute_paths_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::PathBuf;

use std::process::Command;

/// The home folders' parents, each written in two pieces so this file never holds one itself.
const HOME_PARENTS: [&str; 2] = [concat!("/Us", "ers/"), concat!("/ho", "me/")];
/// The listing of the tree.
const TREE_LISTING: [&str; 4] = ["ls-files", "--cached", "--others", "--exclude-standard"];
/// The frozen Python that holds one: a fixture and a default path of scripts no edit may touch.
const ALLOWED: [&str; 2] = [
    "docs/detail-notes/seoul/s1-handover/tp5build/gen_dryrun.py",
    "tools/dash/tests/test_procview.py",
];

/// Whether `line` holds a home parent followed by a name (no slash, no space) and a slash.
fn holds_home_path(line: &str) -> bool {
    HOME_PARENTS.iter().any(|parent| {
        line.match_indices(parent).any(|(at, _)| {
            let rest = &line[at + parent.len()..];
            let name = rest.find(['/', ' ', '\t']).filter(|end| rest[*end..].starts_with('/'));
            name.is_some_and(|end| end > 0)
        })
    })
}

#[test]
fn the_matcher_flags_a_home_path_and_passes_a_relative_one() {
    let planted = format!("see {}someone/file", HOME_PARENTS[0]);
    assert!(holds_home_path(&planted));
    assert!(holds_home_path(&format!("x {}a/b", HOME_PARENTS[1])));
    assert!(!holds_home_path("see <repo>/file and $MOONLIGHT_ROOT/uploads"));
    assert!(
        !holds_home_path(&format!("a bare {}", HOME_PARENTS[0])),
        "no name and slash after it"
    );
    assert!(
        !holds_home_path(&format!("{}name only", HOME_PARENTS[0])),
        "no slash after the name"
    );
}

#[test]
fn no_file_holds_an_absolute_home_path() {
    let root = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let listed = Command::new("git")
        .args(TREE_LISTING)
        .current_dir(&root)
        .output()
        .expect("git runs");
    assert!(listed.status.success(), "git ls-files failed");
    let files: Vec<String> = String::from_utf8_lossy(&listed.stdout)
        .lines()
        .map(str::to_owned)
        .collect();
    let mut found: Vec<String> = Vec::new();
    for path in files.iter().filter(|p| !ALLOWED.contains(&p.as_str())) {
        let Ok(bytes) = fs::read(root.join(path)) else {
            continue;
        };
        if bytes.contains(&0) {
            continue;
        }
        let text = String::from_utf8_lossy(&bytes);
        for (i, _) in text.lines().enumerate().filter(|(_, line)| holds_home_path(line)) {
            found.push(format!("{path}:{}", i + 1));
        }
    }
    assert!(
        found.is_empty(),
        "absolute home paths (name them <repo>/... or $MOONLIGHT_ROOT/..., docs/ops/rules.md \"No absolute paths\"):\n{}",
        found.join("\n")
    );
}
