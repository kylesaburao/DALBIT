//! A test file that is new in the working tree, not yet added to git, is a suite: it is listed for its own change and
//! for a change to the module it requires. Discovery that lists only git's tracked files misses it, so the answer for
//! its module is "run the full suite" (nothing found reads the new file) and the new test is never named. Each test
//! runs the tool on a temporary git repo, with a hold file that doesn't exist.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use whichsuites::closures::Repo;
use whichsuites::consts::ONLY;
use whichsuites::patterns::Patterns;
use whichsuites::run::{EXIT_OK, Place, main_with};

const MODULE: &str = "studio/x/Mod.luau";
const OLD_TEST: &str = "studio/x/tests/old.luau";
const NEW_TEST: &str = "studio/x/tests/new.luau";
const NEW_NAME: &str = "x/tests/new.luau";
const HOLD_FILE: &str = "no-hold.json";

fn git(dir: &Path, args: &[&str]) {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
}

fn write(dir: &Path, path: &str, text: &str) {
    let full = dir.join(path);
    fs::create_dir_all(full.parent().unwrap()).unwrap();
    fs::write(full, text).unwrap();
}

/// A repo with a module and a committed test that doesn't read it, then a new test, left untracked, that requires it.
fn repo(name: &str) -> PathBuf {
    let base = std::env::temp_dir().join(format!("whichsuites-new-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&base);
    let dir = base.join("repo");
    fs::create_dir_all(&dir).unwrap();
    git(&dir, &["init", "-q", "-b", "main"]);
    git(&dir, &["config", "user.email", "t@t"]);
    git(&dir, &["config", "user.name", "t"]);
    write(&dir, MODULE, "return {}\n");
    write(&dir, OLD_TEST, &format!("-- luau {OLD_TEST}\nprint(1)\n"));
    git(&dir, &["add", "."]);
    git(&dir, &["commit", "-q", "-m", "base"]);
    write(
        &dir,
        NEW_TEST,
        &format!("-- luau {NEW_TEST}\nlocal Mod = require(\"../Mod\")\nprint(Mod)\n"),
    );
    dir
}

/// The first line which_suites prints for the diff from HEAD to the working tree in `dir`.
fn run_line(dir: &Path) -> String {
    let hold = dir.join(HOLD_FILE).to_string_lossy().into_owned();
    let place = Place {
        cwd: dir,
        hold_file: &hold,
    };
    let (mut out, mut err) = (Vec::new(), Vec::new());
    let code = main_with("which_suites", &["HEAD".to_owned()], &place, &mut out, &mut err);
    assert_eq!(code, EXIT_OK, "{}", String::from_utf8_lossy(&err));
    String::from_utf8(out).unwrap().lines().next().unwrap().to_owned()
}

fn picks(line: &str, name: &str) -> bool {
    line.split_whitespace()
        .collect::<Vec<_>>()
        .windows(2)
        .any(|w| w[0] == ONLY && w[1] == name)
}

#[test]
fn an_untracked_test_file_is_discovered() {
    let dir = repo("discovered");
    let names: Vec<String> = Repo::open(&dir)
        .unwrap()
        .suites(&Patterns::new().unwrap())
        .unwrap()
        .into_iter()
        .map(|(name, _)| name)
        .collect();
    assert!(names.iter().any(|n| n == NEW_NAME), "{names:?}");
}

#[test]
fn an_untracked_test_file_selects_itself() {
    let dir = repo("itself");
    let line = run_line(&dir);
    assert!(picks(&line, NEW_NAME), "{line}");
}

#[test]
fn an_untracked_test_file_is_selected_for_its_modules_change() {
    let dir = repo("module");
    write(&dir, MODULE, "return { changed = true }\n");
    let line = run_line(&dir);
    assert!(picks(&line, NEW_NAME), "{line}");
}
