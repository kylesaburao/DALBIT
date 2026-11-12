//! Known reds against the FAIL store (`cache/run_suites_fails/`) on a temporary repo (its own `cache/`, as its git
//! common dir is its own), run as cache_test.rs runs the binary. Each test names the failure it catches:
//! - `a_branch_run_at_another_key_keeps_mains_fail`: a branch's run of a suite at another key evicting main's stored
//!   FAIL (the result store keeps one entry per suite), so a later run at main's key prints FAIL, not KNOWN RED;
//! - `a_branch_fail_at_mains_key_keeps_mains_commit`: a FAIL at main's key run at a commit off main replacing main's
//!   commit in the FAIL store, so the next run at that key prints FAIL;
//! - `a_pass_stores_no_fail`: a PASS (or a FAIL) written to the FAIL store under the wrong suite, or a PASS written at
//!   all.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use cache::Cache;
use common::machine_lock::{FULL_SUITE_HELD_ENV, LOCK_HELD_ENV};
use suites::app::POOL_FILE_ENV;
use suites::record::fails::FAILS_TOOL;

const BIN: &str = env!("CARGO_BIN_EXE_run_suites");
const PASS: &str = "x/tests/a_pass.sh";
const FAIL: &str = "x/tests/b_fail.sh";

struct Repo {
    dir: PathBuf,
    out: PathBuf,
}

fn git(dir: &Path, args: &[&str]) -> String {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    String::from_utf8(out.stdout).unwrap().trim().to_owned()
}

impl Repo {
    fn new(name: &str) -> Self {
        let base = std::env::temp_dir().join(format!("suites-knownred-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let dir = base.join("repo");
        let out = base.join("out");
        fs::create_dir_all(dir.join("studio/x/tests")).unwrap();
        fs::create_dir_all(&out).unwrap();
        git(&dir, &["init", "-q", "-b", "main"]);
        git(&dir, &["config", "user.email", "t@t"]);
        git(&dir, &["config", "user.name", "t"]);
        fs::write(dir.join(".gitignore"), "/cache/\n").unwrap();
        fs::write(
            dir.join("studio/x/tests/a_pass.sh"),
            "# sh studio/x/tests/a_pass.sh\necho ok 1\n",
        )
        .unwrap();
        fs::write(
            dir.join("studio/x/tests/b_fail.sh"),
            "# sh studio/x/tests/b_fail.sh\necho FAIL b\nexit 1\n",
        )
        .unwrap();
        git(&dir, &["add", "."]);
        git(&dir, &["commit", "-q", "-m", "suites"]);
        Self { dir, out }
    }

    fn run(&self, args: &[&str], log: &str) -> (String, String) {
        let log = self.out.join(log);
        let out: Output = Command::new(BIN)
            .args(args)
            .arg("--log")
            .arg(&log)
            .current_dir(&self.dir)
            .env(LOCK_HELD_ENV, std::process::id().to_string())
            .env(FULL_SUITE_HELD_ENV, std::process::id().to_string())
            .env(
                POOL_FILE_ENV,
                std::env::temp_dir().join(format!("suites-test-pool-{}", std::process::id())),
            )
            .output()
            .unwrap();
        let times = fs::read_to_string(format!("{}.times", log.display())).unwrap_or_default();
        (suites::parity::mask(&String::from_utf8_lossy(&out.stdout)), times)
    }

    /// Commits `text` as `path` on the branch checked out.
    fn commit(&self, path: &str, text: &str) {
        fs::write(self.dir.join(path), text).unwrap();
        git(&self.dir, &["add", "."]);
        git(&self.dir, &["commit", "-q", "-m", path]);
    }

    /// Main's FAIL at b_fail's key, then a branch run of b_fail at another key; leaves a new branch from main checked
    /// out. Returns main's short sha.
    fn main_fail_then_branch_elsewhere(&self) -> String {
        self.run(&["--only", "b_fail", "--cache"], "main.log");
        let main = git(&self.dir, &["rev-parse", "--short=9", "main"]);
        git(&self.dir, &["checkout", "-q", "-b", "topic"]);
        self.commit(
            "studio/x/tests/b_fail.sh",
            "# sh studio/x/tests/b_fail.sh\necho FAIL c\nexit 1\n",
        );
        let (topic, _) = self.run(&["--only", "b_fail", "--cache"], "topic.log");
        assert_eq!(
            topic,
            "FAIL x/tests/b_fail.sh (exit 1)\n     FAIL c\nDONE 0 passed, 1 failed\n"
        );
        git(&self.dir, &["checkout", "-q", "-b", "other", "main"]);
        main
    }
}

fn known_red(sha: &str) -> String {
    format!("KNOWN RED on main {sha}: {FAIL}\n     FAIL b\nDONE 0 passed, 0 failed, 1 known red on main\n")
}

#[test]
fn a_branch_run_at_another_key_keeps_mains_fail() {
    let repo = Repo::new("evict");
    let main = repo.main_fail_then_branch_elsewhere();
    let (out, _) = repo.run(&["--only", "b_fail", "--known-red"], "known.log");
    assert_eq!(out, known_red(&main));
    let (out, times) = repo.run(&["--only", "b_fail", "--cache", "--known-red"], "cached.log");
    assert!(
        times.contains(&format!("{FAIL}\trun\t")),
        "main's result was evicted, so it ran: {times}"
    );
    assert_eq!(out, known_red(&main));
}

#[test]
fn a_branch_fail_at_mains_key_keeps_mains_commit() {
    let repo = Repo::new("overwrite");
    let main = repo.main_fail_then_branch_elsewhere();
    repo.commit("notes.txt", "off main\n");
    let (out, times) = repo.run(&["--only", "b_fail", "--cache", "--known-red"], "off.log");
    assert!(times.contains(&format!("{FAIL}\trun\t")), "{times}");
    assert_eq!(out, known_red(&main));
    let (out, _) = repo.run(&["--only", "b_fail", "--known-red"], "again.log");
    assert_eq!(out, known_red(&main));
}

#[test]
fn a_pass_stores_no_fail() {
    let repo = Repo::new("pass");
    repo.run(&["--only", "x/tests/", "--cache"], "all.log");
    let fails = Cache::open(&repo.dir, FAILS_TOOL).unwrap();
    assert_eq!(fails.list(&format!("{PASS}#")).unwrap(), []);
    assert_eq!(fails.list(&format!("{FAIL}#")).unwrap().len(), 1);
    assert_eq!(fails.list("").unwrap().len(), 1);
}
