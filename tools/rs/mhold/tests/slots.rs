//! `mhold slots` as a binary on a test pool: the command runs while the slots are held, with the hold's variables, and
//! its exit code comes back. Each command prints what it sees, then waits on its stdin, so the test probes the pool
//! while it runs and ends it by closing that stdin; no wait is on the clock.
//!
//! - `holds_its_slots_while_the_command_runs`: catches a hold that takes no slots or keeps them after the command, and
//!   a command that doesn't inherit them (`MOONLIGHT_LOCK_HELD`, `MOONLIGHT_LOCK_SLOTS`) or runs uncapped.
//! - `under_an_ancestor_it_takes_none`: catches a nested hold that takes slots while its ancestor holds some (hold and
//!   wait), or runs more threads than the ancestor holds.
//! - `a_lower_cap_stands_and_the_code_passes_through`: catches a hold that raises a caller's `CARGO_BUILD_JOBS`, or
//!   loses the command's exit code or a signal's.
//!
//! Run: cargo test -p mhold --test slots
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use common::machine_lock::{LOCK_HELD_ENV, LOCK_SLOTS_ENV, Pool, pool_size};
use mhold::caps::{BUILD_SLOTS, CAPPED_ENVS, CHECK_SLOTS};
use mhold::hold::SIGNAL_EXIT_BASE;
use support::{lines, mhold, next, test_dir};

/// Prints the hold's variables on one line, then waits for stdin to end.
const SHOW_AND_WAIT: &str =
    r#"echo "$MOONLIGHT_LOCK_HELD|$MOONLIGHT_LOCK_SLOTS|$CARGO_BUILD_JOBS|$RUST_TEST_THREADS"; cat >/dev/null"#;
/// SIGTERM's number, which a command killed by it adds to [`SIGNAL_EXIT_BASE`].
const SIGTERM: i32 = 15;

fn probe(dir: &std::path::Path) -> usize {
    Pool::new(dir.join("pool.lock"), None, 0)
        .unwrap()
        .probe_held()
        .unwrap()
        .len()
}

#[test]
fn holds_its_slots_while_the_command_runs() {
    let dir = test_dir("holds");
    let mut child = mhold(&dir)
        .args(["slots", "build", "--quiet", "--", "sh", "-c", SHOW_AND_WAIT])
        .spawn()
        .unwrap();
    let out = lines(&mut child);
    let taken = BUILD_SLOTS.min(pool_size());
    assert_eq!(next(&out), format!("{}|{taken}|{taken}|{taken}", child.id()));
    assert_eq!(probe(&dir), taken);
    drop(child.stdin.take());
    assert_eq!(child.wait().unwrap().code(), Some(0));
    assert_eq!(probe(&dir), 0);
}

#[test]
fn under_an_ancestor_it_takes_none() {
    let dir = test_dir("ancestor");
    let held = 3;
    assert!(held < CHECK_SLOTS);
    let mut child = mhold(&dir)
        .env(LOCK_HELD_ENV, "4242")
        .env(LOCK_SLOTS_ENV, held.to_string())
        .args(["slots", "check", "--", "sh", "-c", SHOW_AND_WAIT])
        .spawn()
        .unwrap();
    let out = lines(&mut child);
    assert_eq!(next(&out), format!("4242|{held}|{held}|{held}"));
    assert_eq!(probe(&dir), 0);
    drop(child.stdin.take());
    assert_eq!(child.wait().unwrap().code(), Some(0));
}

#[test]
fn a_lower_cap_stands_and_the_code_passes_through() {
    let dir = test_dir("codes");
    let mut child = mhold(&dir)
        .env(CAPPED_ENVS[0], "1")
        .args([
            "slots",
            "check",
            "--quiet",
            "--",
            "sh",
            "-c",
            r#"echo "$CARGO_BUILD_JOBS"; exit 7"#,
        ])
        .spawn()
        .unwrap();
    drop(child.stdin.take());
    let out = lines(&mut child);
    assert_eq!(next(&out), "1");
    assert_eq!(child.wait().unwrap().code(), Some(7));
    let status = mhold(&dir)
        .args(["slots", "check", "--quiet", "--", "sh", "-c", "kill -TERM $$"])
        .status()
        .unwrap();
    assert_eq!(status.code(), Some(SIGNAL_EXIT_BASE + SIGTERM));
}
