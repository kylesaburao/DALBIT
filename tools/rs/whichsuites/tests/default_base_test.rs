//! The default base is the branch's own range: `git merge-base HEAD origin/main` to the working tree. On a scratch repo
//! whose main moves after the branch point, in a file the branch doesn't touch, the suite that reads only that file is
//! not listed, before and after the branch is rebased onto main's tip. It catches a diff taken against main's tip
//! (or its working tree) rather than the fork point, which hands main's newer changes to the branch.
//!
//! Run: cargo test -p whichsuites --test default_base_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use whichsuites::consts::ONLY;
use whichsuites::run::{EXIT_OK, Place, main_with};

const MOD: &str = "studio/x/Mod.luau";
const OTHER: &str = "studio/x/Other.luau";
const MOD_TEST: &str = "studio/x/tests/mod_test.luau";
const OTHER_TEST: &str = "studio/x/tests/other_test.luau";
const MOD_NAME: &str = "x/tests/mod_test.luau";
const OTHER_NAME: &str = "x/tests/other_test.luau";
const HOLD_FILE: &str = "no-hold.json";

fn git(dir: &Path, args: &[&str]) -> String {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    String::from_utf8(out.stdout).unwrap().trim_end().to_owned()
}

fn write(dir: &Path, path: &str, text: &str) {
    let full = dir.join(path);
    fs::create_dir_all(full.parent().unwrap()).unwrap();
    fs::write(full, text).unwrap();
}

/// A repo on `main` with two modules and a test for each.
fn repo(name: &str) -> PathBuf {
    let base = std::env::temp_dir().join(format!("whichsuites-default-base-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&base);
    let dir = base.join("repo");
    fs::create_dir_all(&dir).unwrap();
    git(&dir, &["init", "-q", "-b", "main"]);
    git(&dir, &["config", "user.email", "t@t"]);
    git(&dir, &["config", "user.name", "t"]);
    for (module, test, local) in [(MOD, MOD_TEST, "Mod"), (OTHER, OTHER_TEST, "Other")] {
        write(&dir, module, "return {}\n");
        write(
            &dir,
            test,
            &format!("-- luau {test}\nlocal M = require(\"../{local}\")\nprint(M)\n"),
        );
    }
    git(&dir, &["add", "."]);
    git(&dir, &["commit", "-q", "-m", "base"]);
    dir
}

fn commit(dir: &Path, path: &str, message: &str) -> String {
    write(dir, path, &format!("return {{ {message:?} }}\n"));
    git(dir, &["add", "."]);
    git(dir, &["commit", "-q", "-m", message]);
    git(dir, &["rev-parse", "HEAD"])
}

/// The names the default selection's run line picks, in the repo.
fn picked(dir: &Path) -> Vec<String> {
    let hold = dir.join(HOLD_FILE).to_string_lossy().into_owned();
    let place = Place {
        cwd: dir,
        hold_file: &hold,
    };
    let (mut out, mut err) = (Vec::new(), Vec::new());
    let code = main_with("which_suites", &[], &place, &mut out, &mut err);
    assert_eq!(code, EXIT_OK, "{}", String::from_utf8_lossy(&err));
    let text = String::from_utf8(out).unwrap();
    let words: Vec<&str> = text.lines().next().unwrap().split_whitespace().collect();
    words
        .windows(2)
        .filter(|w| w[0] == ONLY)
        .map(|w| w[1].to_owned())
        .collect()
}

#[test]
fn mains_newer_changes_are_not_the_branchs() {
    let dir = repo("moves-on");
    let base = git(&dir, &["rev-parse", "HEAD"]);
    git(&dir, &["checkout", "-q", "-b", "feature"]);
    let main = {
        git(&dir, &["checkout", "-q", "main"]);
        let tip = commit(&dir, OTHER, "main changes Other");
        git(&dir, &["update-ref", "refs/remotes/origin/main", &tip]);
        tip
    };
    git(&dir, &["checkout", "-q", "feature"]);
    assert_eq!(git(&dir, &["rev-parse", "HEAD"]), base);
    commit(&dir, MOD, "the branch changes Mod");
    assert_eq!(picked(&dir), [MOD_NAME], "before the rebase");
    git(&dir, &["rebase", "-q", &main]);
    assert_eq!(picked(&dir), [MOD_NAME], "after the rebase onto main's tip");
    assert!(!picked(&dir).iter().any(|name| name == OTHER_NAME));
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}
