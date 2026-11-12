//! Shared helpers for the integration tests: a fresh folder per test under the target's temp dir (never the real
//! lock paths), bounded waits and the Python side of the interop tests.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::time::{Duration, Instant};

/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung (a deadlock, say).
pub const HANG_GUARD: Duration = Duration::from_secs(600);
/// Between a bounded wait's checks.
pub const WAIT_STEP: Duration = Duration::from_millis(5);

/// An empty folder for the test `name`, wiped first so no earlier run's holder text is left.
pub fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("common-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// The pool path for the test `name`, in its own folder.
pub fn pool_path(name: &str) -> PathBuf {
    test_dir(name).join("pool.lock")
}

/// Waits until `ready` holds, failing the test as a hang at [`HANG_GUARD`].
pub fn wait_until(what: &str, mut ready: impl FnMut() -> bool) {
    let start = Instant::now();
    while !ready() {
        assert!(start.elapsed() < HANG_GUARD, "hang: no {what} within {HANG_GUARD:?}");
        std::thread::sleep(WAIT_STEP);
    }
}

/// True once the file at `path` has contents (a waiter writes its details into the queue file before it blocks on
/// the slots).
pub fn has_contents(path: &Path) -> bool {
    fs::metadata(path).is_ok_and(|meta| meta.len() > 0)
}

/// The repo's `studio/gates` folder, which holds machine_lock.py.
pub fn gates_dir() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../../studio/gates")
        .canonicalize()
        .unwrap()
}

/// `python3 -I` running `code` with machine_lock importable (`sys.argv[1]` is the gates folder) and `args` after it.
pub fn python(code: &str, args: &[&str]) -> Command {
    let prelude = "import sys; sys.path.insert(0, sys.argv[1]); import machine_lock\n";
    let mut command = Command::new("python3");
    command
        .arg("-I")
        .arg("-c")
        .arg(format!("{prelude}{code}"))
        .arg(gates_dir())
        .args(args);
    command
}

/// Runs a Python snippet and returns its stdout, failing the test on a non-zero exit.
pub fn python_output(code: &str, args: &[&str]) -> String {
    let output = python(code, args).output().unwrap();
    assert!(
        output.status.success(),
        "python failed: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap()
}

/// Spawns a Python child with piped stdin and stdout.
pub fn python_child(code: &str, args: &[&str]) -> Child {
    python(code, args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap()
}
