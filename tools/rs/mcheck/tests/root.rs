//! The root: a call from a linked worktree writes to the main checkout's journal (git's common dir's parent) and
//! records the worktree's branch, read from the repository's files with no git process (the same answer git gives);
//! a detached worktree records no branch; `GIT_DIR` falls back to git; `MCHECK_ROOT` overrides the root; outside a
//! repository without it, nothing is written and the call exits 1.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::{Path, PathBuf};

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
    assert!(
        command(&main, None, None, &["note", "63/x", "return"])
            .output()
            .unwrap()
            .status
            .success()
    );
    assert_eq!(lines(root, "b4").len(), 2);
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

/// A PATH with no git on it.
fn no_git_path(dir: &Path) -> PathBuf {
    let empty = dir.join("empty-bin");
    fs::create_dir_all(&empty).unwrap();
    empty
}

#[test]
fn the_root_and_branch_are_read_without_git() {
    let dir = test_dir("no-git");
    let main = dir.join("main");
    repo(&main);
    let linked = dir.join("linked");
    git(
        &main,
        &["worktree", "add", "-q", "-b", "feature", linked.to_str().unwrap()],
    );
    let start = ["start", "63/x", "--owner", "b4", "--title", "x"];
    let output = command(&linked, None, None, &start)
        .env("PATH", no_git_path(&dir))
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    let written = lines(&main, "b4");
    assert!(written[0].contains("\"branch\":\"feature\""));
    let output = command(&main, None, None, &["step", "63/x", "build", "1/2"])
        .env("PATH", no_git_path(&dir))
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    assert_eq!(lines(&main, "b4").len(), 2);
}

#[test]
fn a_detached_worktree_has_no_branch() {
    let dir = test_dir("detached");
    let main = dir.join("main");
    repo(&main);
    let linked = dir.join("linked");
    git(&main, &["worktree", "add", "-q", "--detach", linked.to_str().unwrap()]);
    let start = ["start", "63/x", "--owner", "b4", "--title", "x"];
    let output = command(&linked, None, None, &start).output().unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    let written = lines(&main, "b4");
    assert!(!written[0].contains("\"branch\""), "{}", written[0]);
}

#[test]
fn git_dir_set_falls_back_to_git() {
    let dir = test_dir("git-dir");
    let main = dir.join("main");
    repo(&main);
    let elsewhere = dir.join("elsewhere");
    fs::create_dir_all(&elsewhere).unwrap();
    let output = command(&elsewhere, None, None, &["note", "t", "x", "--writer", "w"])
        .env("GIT_DIR", main.join(".git"))
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    assert_eq!(lines(&main, "w").len(), 1);
}
