//! `tablemeshes blender` as a binary on a test pool, with a stand-in program for Blender: it takes its slots in one call,
//! gives the program `--threads N` before the caller's arguments, marks it as a holder, and passes its exit code (and a
//! signal's) back; under an ancestor's slots it takes none.
//!
//! - `takes_its_slots_and_passes_threads_and_arguments`: catches a run that takes no slots, a wrong thread count, the
//!   caller's arguments reordered or lost, or a child that is not marked as a holder.
//! - `under_an_ancestor_it_takes_none`: catches a nested run that takes slots while its ancestor holds some (hold and
//!   wait), or more threads than the ancestor holds.
//! - `the_exit_code_and_a_signal_pass_through`: catches a lost exit code or a signal reported as success.
//!
//! Run: cargo test -p tablemeshes --test blender
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use common::machine_lock::{LOCK_HELD_ENV, LOCK_SLOTS_ENV, POOL_FILE_ENV};
use tablemeshes::blender::{PROGRAM_ENV, SIGNAL_EXIT_BASE};

const BIN: &str = env!("CARGO_BIN_EXE_tablemeshes");
/// SIGTERM's number.
const SIGTERM: i32 = 15;
/// The stand-in program: prints its arguments and the hold's variables, then exits with the code in `$FAKE_EXIT` (or
/// kills itself with SIGTERM when that is `term`).
const FAKE: &str = r#"#!/bin/sh
echo "args:$*"
echo "env:$MOONLIGHT_LOCK_HELD|$MOONLIGHT_LOCK_SLOTS"
if [ "$FAKE_EXIT" = term ]; then kill -TERM $$; fi
exit "${FAKE_EXIT:-0}"
"#;

/// An empty folder for the test `name`, holding the stand-in program as `fake`.
fn test_dir(name: &str) -> (PathBuf, PathBuf) {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("tablemeshes-tests")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    let fake = dir.join("fake");
    fs::write(&fake, FAKE).unwrap();
    fs::set_permissions(&fake, fs::Permissions::from_mode(0o755)).unwrap();
    (dir, fake)
}

/// The binary with its own pool and the stand-in program, none of the hold's variables inherited.
fn run(dir: &Path, fake: &Path, args: &[&str], env: &[(&str, &str)]) -> Output {
    let mut command = Command::new(BIN);
    command
        .env(POOL_FILE_ENV, dir.join("pool.lock"))
        .env(PROGRAM_ENV, fake)
        .env_remove(LOCK_HELD_ENV)
        .env_remove(LOCK_SLOTS_ENV)
        .args(args);
    for (name, value) in env {
        command.env(name, value);
    }
    command.output().unwrap()
}

fn stdout(output: &Output) -> String {
    String::from_utf8_lossy(&output.stdout).into_owned()
}

#[test]
fn takes_its_slots_and_passes_threads_and_arguments() {
    let (dir, fake) = test_dir("slots");
    let output = run(
        &dir,
        &fake,
        &["blender", "--slots", "2", "--", "--background", "--", "--items", "a"],
        &[],
    );
    assert_eq!(output.status.code(), Some(0));
    let text = stdout(&output);
    assert!(text.contains("args:--threads 2 --background -- --items a"), "{text}");
    let held = text.lines().find_map(|l| l.strip_prefix("env:")).unwrap();
    let (pid, slots) = held.split_once('|').unwrap();
    assert!(pid.parse::<u32>().is_ok(), "{held}");
    assert_eq!(slots, "2");
}

#[test]
fn under_an_ancestor_it_takes_none() {
    let (dir, fake) = test_dir("ancestor");
    let held = [(LOCK_HELD_ENV, "4242"), (LOCK_SLOTS_ENV, "3")];
    let output = run(&dir, &fake, &["blender", "--slots", "8", "--", "-b"], &held);
    assert_eq!(output.status.code(), Some(0));
    let text = stdout(&output);
    assert!(text.contains("args:--threads 3 -b"), "{text}");
    assert!(text.contains("env:4242|3"), "the ancestor's variables stand: {text}");
}

#[test]
fn the_exit_code_and_a_signal_pass_through() {
    let (dir, fake) = test_dir("codes");
    let failed = run(
        &dir,
        &fake,
        &["blender", "--slots", "1", "--", "-b"],
        &[("FAKE_EXIT", "7")],
    );
    assert_eq!(failed.status.code(), Some(7));
    let killed = run(
        &dir,
        &fake,
        &["blender", "--slots", "1", "--", "-b"],
        &[("FAKE_EXIT", "term")],
    );
    assert_eq!(killed.status.code(), Some(SIGNAL_EXIT_BASE + SIGTERM));
}

#[test]
fn a_bad_command_line_is_a_usage_error() {
    let (dir, fake) = test_dir("usage");
    assert_eq!(run(&dir, &fake, &["blender", "-b"], &[]).status.code(), Some(2));
    assert_eq!(run(&dir, &fake, &["bake"], &[]).status.code(), Some(2));
}

#[test]
fn cosmetics_batch_never_announces_or_reuses_a_failed_export() {
    let (dir, fake) = test_dir("cosmetics");
    let script = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../meshes/export_all.sh");
    fs::write(
        &fake,
        r#"#!/bin/sh
echo "$*" >> "$MOONLIGHT_ROOT/calls"
case "$*" in *"--python-exit-code 1 --python "*) ;; *) exit 99;; esac
if [ "$FAKE_MODE" = "error" ]; then exit 17; fi
while [ "$1" != --upload ]; do shift; done
mkdir -p "$2"
echo header > "$2/upload_list.tsv"
if [ "$FAKE_MODE" = "bad" ]; then echo 'reimport_ok False'; fi
echo DONE
"#,
    )
    .unwrap();
    for (mode, code) in [("error", 17), ("bad", 1), ("ok", 0)] {
        let calls = dir.join("calls");
        fs::write(&calls, "").unwrap();
        let output = Command::new("zsh")
            .arg(&script)
            .arg(dir.join("out"))
            .arg("specs.json")
            .env("MOONLIGHT_ROOT", &dir)
            .env("MOONLIGHT_UPLOADS", dir.join("uploads"))
            .env(PROGRAM_ENV, &fake)
            .env("FAKE_MODE", mode)
            .output()
            .unwrap();
        assert_eq!(output.status.code(), Some(code), "{output:?}");
        assert_eq!(stdout(&output).contains("ALLDONE"), code == 0);
        let log = fs::read_to_string(&calls).unwrap();
        if code == 0 {
            assert!(log.contains("--uploaded "));
        } else {
            assert_eq!(log.lines().count(), 1);
            assert!(!stdout(&output).contains("DONE vip"));
        }
    }
}
