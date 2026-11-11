//! The root: a call from a linked worktree writes to the main checkout's journal (git's common dir's parent) and
//! records the worktree's branch; `MCHECK_ROOT` overrides the root; outside a repository without it, nothing is
//! written and the call exits 1.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::Path;

use mcheck::error::{NOT_WRITTEN_EXIT, WRITTEN_EXIT};
use support::{command, git, journal, lines, repo, test_dir};

#[test]
fn a_linked_worktree_writes_to_the_main_checkout() {
    let dir = test_dir("linked");
    let main = dir.join("main");
    repo(&main);
    let linked = dir.join("linked");
    git(
        &main,
        &["worktree", "add", "-q", "-b", "feature", linked.to_str().unwrap()],
    );
    let sub = linked.join("deep");
    fs::create_dir_all(&sub).unwrap();
    let start = ["start", "63/x", "--owner", "b4", "--title", "x"];
    let output = command(&sub, None, None, &start).output().unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    let common = git(&linked, &["rev-parse", "--path-format=absolute", "--git-common-dir"]);
    let root = Path::new(&common).parent().unwrap();
    assert_eq!(root.canonicalize().unwrap(), main.canonicalize().unwrap());
    let written = lines(root, "b4");
    assert_eq!(written.len(), 1);
    assert!(written[0].contains("\"branch\":\"feature\""));
    assert!(!journal(&linked, "b4").exists());
}

#[test]
fn mcheck_root_overrides_the_repository() {
    let dir = test_dir("override");
    let main = dir.join("main");
    repo(&main);
    let elsewhere = dir.join("elsewhere");
    fs::create_dir_all(&elsewhere).unwrap();
    let output = command(&main, Some(&elsewhere), None, &["note", "t", "x", "--writer", "w"])
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT));
    assert_eq!(lines(&elsewhere, "w").len(), 1);
    assert!(!main.join("status").exists());
}

#[test]
fn outside_a_repository_without_a_root_nothing_is_written() {
    let dir = test_dir("no-repo");
    let output = command(&dir, None, None, &["note", "t", "x", "--writer", "w"])
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(NOT_WRITTEN_EXIT));
    assert!(String::from_utf8_lossy(&output.stderr).starts_with("mcheck: no root: "));
}
