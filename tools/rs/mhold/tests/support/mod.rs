//! Shared helpers for mhold's tests: a fresh folder per test under the target's temp dir (the pool and landing queue
//! live there, never at the machine's paths), the binary with a clean environment, and a child's stdout lines read on a
//! thread so a test waits on them with a hang guard only.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::io::{BufRead, BufReader};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdout, Command, Stdio};
use std::sync::mpsc::{self, Receiver};
use std::thread;
use std::time::Duration;

use common::machine_lock::{LANDING_LOCK_ENV, LOCK_HELD_ENV, LOCK_SLOTS_ENV, POOL_FILE_ENV};
use mhold::caps::CAPPED_ENVS;

/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung.
pub const HANG_GUARD: Duration = Duration::from_secs(600);
/// The binary under test.
pub const BIN: &str = env!("CARGO_BIN_EXE_mhold");

/// An empty folder for the test `name`.
pub fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("mhold-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// The binary with the test's own pool and landing queue in `dir`, and none of the hold's variables inherited from
/// the test's own environment (`check.sh` runs the tests under a hold).
pub fn mhold(dir: &Path) -> Command {
    let mut command = Command::new(BIN);
    command
        .env(POOL_FILE_ENV, dir.join("pool.lock"))
        .env(LANDING_LOCK_ENV, dir.join("landing.lock"))
        .env_remove(LOCK_HELD_ENV)
        .env_remove(LOCK_SLOTS_ENV)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::inherit());
    for name in CAPPED_ENVS {
        command.env_remove(name);
    }
    command
}

/// The child's stdout lines, read on a thread.
pub fn lines(child: &mut Child) -> Receiver<String> {
    let stdout: ChildStdout = child.stdout.take().unwrap();
    let (sender, receiver) = mpsc::channel();
    thread::spawn(move || {
        for line in BufReader::new(stdout).lines() {
            if sender.send(line.unwrap()).is_err() {
                return;
            }
        }
    });
    receiver
}

/// The next line, failing the test as a hang at [`HANG_GUARD`].
pub fn next(lines: &Receiver<String>) -> String {
    lines.recv_timeout(HANG_GUARD).unwrap()
}
