//! Shared helpers for mjob's tests: a fresh folder per test under the target's temp dir, a temp git repo, a test
//! jobs root and pool (never the machine's), and fake checks that are shell one-liners.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use common::runlog::DONE_PREFIX;
use mjob::checks::{Args, Check, ROOT_DIR, Slots};
use mjob::runner::{self, Config, Outcome, Request};
use mjob::stop::Stop;

/// The test pool's size.
pub const POOL_SIZE: usize = 3;

/// An empty folder for the test `name`.
pub fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("mjob-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// Runs git in `dir` with a fixed identity and no signing or hooks, failing the test on an error; its stdout.
pub fn git(dir: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .arg("-C")
        .arg(dir)
        .args([
            "-c",
            "user.name=mjob test",
            "-c",
            "user.email=mjob@test",
            "-c",
            "commit.gpgsign=false",
            "-c",
            "core.hooksPath=/dev/null",
        ])
        .args(args)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap().trim().to_owned()
}

/// Commits `files` (path, text) in the repo at `repo` and returns the commit's sha.
pub fn commit(repo: &Path, message: &str, files: &[(&str, &str)]) -> String {
    for (path, text) in files {
        let path = repo.join(path);
        fs::create_dir_all(path.parent().unwrap()).unwrap();
        fs::write(path, text).unwrap();
    }
    git(repo, &["add", "-A"]);
    git(repo, &["commit", "-q", "-m", message]);
    git(repo, &["rev-parse", "HEAD"])
}

/// A test's folders: a git repo with one commit (`README` holding `first`), a jobs root and a pool path.
#[derive(Clone)]
pub struct Fixture {
    pub repo: PathBuf,
    pub jobs_root: PathBuf,
    pub pool: PathBuf,
    pub first: String,
}

impl Fixture {
    pub fn new(name: &str) -> Self {
        let dir = test_dir(name);
        let repo = dir.join("repo");
        fs::create_dir_all(&repo).unwrap();
        git(&repo, &["init", "-q", "-b", "main"]);
        // The repo must be its own top, so no git call reaches the real repo above the target folder.
        assert_eq!(
            Path::new(&git(&repo, &["rev-parse", "--show-toplevel"]))
                .canonicalize()
                .unwrap(),
            repo.canonicalize().unwrap()
        );
        let first = commit(&repo, "first", &[("README", "first\n")]);
        Self {
            repo,
            jobs_root: dir.join("jobs"),
            pool: dir.join("pool.lock"),
            first,
        }
    }

    pub fn config<'a>(&self, checks: &'a [Check], keep: bool) -> Config<'a> {
        Config {
            cwd: self.repo.clone(),
            jobs_root: self.jobs_root.clone(),
            pool_path: self.pool.clone(),
            pool_size: Some(POOL_SIZE),
            inherited_slots: 0,
            checks,
            keep,
            stop: Stop::new(),
            checkin: None,
        }
    }

    /// Runs `check` at `reference` with `args`; the outcome and what the runner printed.
    pub fn run(&self, checks: &[Check], keep: bool, reference: &str, check: &str, args: &[&str]) -> (Outcome, String) {
        let request = Request {
            reference: reference.to_owned(),
            check: check.to_owned(),
            args: args.iter().map(|arg| (*arg).to_owned()).collect(),
        };
        let mut out = Vec::new();
        let outcome = runner::run(&self.config(checks, keep), &request, &mut out).unwrap();
        (outcome, String::from_utf8(out).unwrap())
    }
}

/// A fake check running `script` under `sh -c` in the worktree's root.
pub const fn shell(name: &'static str, script: &'static [&'static str], slots: Slots) -> Check {
    Check {
        name,
        about: "a test check",
        argv: script,
        arg_flag: None,
        workdir: ROOT_DIR,
        slots,
        args: Args::Optional,
    }
}

/// The log's text.
pub fn log_text(outcome: &Outcome) -> String {
    fs::read_to_string(&outcome.paths.log).unwrap()
}

/// Asserts the log's last line is `DONE exit <code>` and returns the log.
pub fn assert_done(outcome: &Outcome, code: i32) -> String {
    let log = log_text(outcome);
    assert_eq!(
        log.lines().last(),
        Some(format!("{DONE_PREFIX}{code}").as_str()),
        "{log}"
    );
    assert_eq!(log.matches(DONE_PREFIX).count(), 1, "{log}");
    log
}
