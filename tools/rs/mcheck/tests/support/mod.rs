//! Shared helpers for mcheck's tests: a fresh folder per test under the target's temp dir, the binary run with a
//! clean environment (a test root, never the machine's, and a notify address no server listens on), temp git repos,
//! and journal reads.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::net::TcpListener;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use mcheck::call::WRITER_ENV;
use mcheck::flush::FLUSH_LOCK_ENV;
use mcheck::flush::due::FLUSH_INTERVAL_ENV;
use mcheck::notify::{NOTIFY_BUDGET_ENV, NOTIFY_TRACE_ENV, SERVER_ADDR_ENV};
use mcheck::root::ROOT_ENV;

/// Git's variables a test run must not inherit.
const GIT_ENV: [&str; 4] = ["GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"];
/// The flush interval every test run uses unless it sets its own: short, so a self-flush a test starts by the way
/// (with the server down) ends soon after the test.
pub const TEST_FLUSH_INTERVAL_MS: &str = "200";
/// The flush lock every test run uses unless it sets its own.
const SHARED_FLUSH_LOCK: &str = "flush.lock";
/// Stops git's repository search above a test folder.
const GIT_CEILING: &str = "GIT_CEILING_DIRECTORIES";

/// The folder every test's folder sits in; git's repository search stops at it.
pub fn tests_root() -> PathBuf {
    Path::new(env!("CARGO_TARGET_TMPDIR")).join("mcheck-tests")
}

/// An empty folder for the test `name`.
pub fn test_dir(name: &str) -> PathBuf {
    let dir = tests_root().join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// A loopback address nothing listens on (a port bound and released).
pub fn refused_addr() -> String {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    listener.local_addr().unwrap().to_string()
}

/// The mcheck binary run in `cwd` with `args`, the root override `root` when given, no inherited mcheck (the notify's
/// test-only budget and trace included) or git variables, git's search stopped at [`tests_root`], the notify sent to `addr` (else a refused address), and the flush
/// lock and stamp under [`tests_root`] with [`TEST_FLUSH_INTERVAL_MS`] (a test may set its own), never the machine's.
pub fn command(cwd: &Path, root: Option<&Path>, addr: Option<&str>, args: &[&str]) -> Command {
    let mut command = Command::new(env!("CARGO_BIN_EXE_mcheck"));
    command.current_dir(cwd).args(args);
    for name in [ROOT_ENV, WRITER_ENV, NOTIFY_BUDGET_ENV, NOTIFY_TRACE_ENV]
        .into_iter()
        .chain(GIT_ENV)
    {
        command.env_remove(name);
    }
    command.env(GIT_CEILING, tests_root());
    command.env(FLUSH_LOCK_ENV, tests_root().join(SHARED_FLUSH_LOCK));
    command.env(FLUSH_INTERVAL_ENV, TEST_FLUSH_INTERVAL_MS);
    if let Some(root) = root {
        command.env(ROOT_ENV, root);
    }
    command.env(SERVER_ADDR_ENV, addr.map_or_else(refused_addr, str::to_owned));
    command
}

/// Runs mcheck under the test root `root` (from `root` itself) with `args`.
pub fn run(root: &Path, args: &[&str]) -> Output {
    command(root, Some(root), None, args).output().unwrap()
}

/// The journal of `writer` under `root`.
pub fn journal(root: &Path, writer: &str) -> PathBuf {
    mcheck::journal::current_path(root, writer)
        .unwrap()
        .unwrap_or_else(|| mcheck::journal::path(root, writer))
}

/// The journal's lines (without newlines).
pub fn lines(root: &Path, writer: &str) -> Vec<String> {
    fs::read_to_string(journal(root, writer))
        .unwrap()
        .lines()
        .map(str::to_owned)
        .collect()
}

/// The integer value of `key` in `line`.
pub fn int(line: &str, key: &str) -> u64 {
    mcheck::json::int_field(line, key).unwrap()
}

/// Runs git in `dir` with a fixed identity, failing the test on an error; its trimmed stdout.
pub fn git(dir: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .arg("-C")
        .arg(dir)
        .args([
            "-c",
            "user.name=mcheck test",
            "-c",
            "user.email=mcheck@test",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(args)
        .env_remove("GIT_DIR")
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap().trim().to_owned()
}

/// A git repository at `dir` with one commit on `main`.
pub fn repo(dir: &Path) {
    fs::create_dir_all(dir).unwrap();
    git(dir, &["init", "-q", "-b", "main"]);
    fs::write(dir.join("README"), "test\n").unwrap();
    git(dir, &["add", "README"]);
    git(dir, &["commit", "-q", "-m", "first"]);
}
