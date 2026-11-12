//! `mgate` (`mjob::gate_slot`): with every machine slot held, the command runs on a reserved slot it holds while it
//! runs, with `MOONLIGHT_LOCK_HELD` set to the holder's pid and `MOONLIGHT_GATE_RESERVED` to its one slot, and its exit code (or 128 plus the signal that killed it)
//! comes back; the slot is free after. No command is a usage error. Every pool lives under the target's temp dir; the
//! binary is run only for its usage error, which takes no slot.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use common::machine_lock::{GATE_RESERVED_ENV, LOCK_HELD_ENV, Pool, reserved_path, reserved_pool, slot_path};
use mjob::gate_slot::{RESERVED_HELD, USAGE, USAGE_EXIT, run_on_reserved};
use mjob::runner::SIGNAL_EXIT_BASE;
use support::test_dir;

/// The machine pool's size here: one slot, so one take fills it.
const MACHINE_SLOTS: usize = 1;
/// The fake gate's own exit code.
const GATE_EXIT: i32 = 7;
/// SIGTERM's number, which the fake gate sends itself.
const SIGTERM: i32 = 15;

fn shell(script: &str, args: &[&Path]) -> Vec<String> {
    let mut command = vec!["sh".to_owned(), "-c".to_owned(), script.to_owned(), "sh".to_owned()];
    command.extend(args.iter().map(|path| path.display().to_string()));
    command
}

/// A machine pool at a fresh path for `name`, with its one slot held.
fn full_machine_pool(name: &str) -> (PathBuf, Pool, common::machine_lock::Slot) {
    let path = test_dir(name).join("pool.lock");
    let machine = Pool::new(&path, Some(MACHINE_SLOTS), 0).unwrap();
    let held = machine.take().unwrap();
    (path, machine, held)
}

#[test]
fn runs_on_a_reserved_slot_with_the_held_env_and_its_exit_code() {
    let (path, machine, held) = full_machine_pool("gate_slot_runs");
    let dir = path.parent().unwrap().to_path_buf();
    let env_out = dir.join("env.txt");
    let slot_out = dir.join("slot.txt");
    let reserved_slot = slot_path(&reserved_path(&path), 0);
    let script = format!(
        "printf '%s %s' \"${LOCK_HELD_ENV}\" \"${GATE_RESERVED_ENV}\" > \"$1\"; cat \"$2\" > \"$3\"; exit {GATE_EXIT}"
    );
    let code = run_on_reserved(&path, &shell(&script, &[&env_out, &reserved_slot, &slot_out])).unwrap();
    assert_eq!(code, GATE_EXIT);
    assert_eq!(
        fs::read_to_string(&env_out).unwrap(),
        format!("{} {RESERVED_HELD}", std::process::id())
    );
    let holder = fs::read_to_string(&slot_out).unwrap();
    assert!(
        holder.starts_with(&format!("pid {} in ", std::process::id())),
        "{holder}"
    );
    assert!(reserved_pool(&path).unwrap().probe_held().unwrap().is_empty());
    assert_eq!(machine.probe_held().unwrap().len(), MACHINE_SLOTS);
    machine.release(held).unwrap();
}

#[test]
fn a_command_killed_by_a_signal_exits_128_plus_it() {
    let (path, machine, held) = full_machine_pool("gate_slot_signal");
    let code = run_on_reserved(&path, &shell("kill -TERM $$", &[])).unwrap();
    assert_eq!(code, SIGNAL_EXIT_BASE + SIGTERM);
    machine.release(held).unwrap();
}

#[test]
fn no_command_is_a_usage_error() {
    let path = test_dir("gate_slot_usage").join("pool.lock");
    let error = run_on_reserved(&path, &[]).unwrap_err();
    assert_eq!(error.kind(), std::io::ErrorKind::InvalidInput);
    assert!(reserved_pool(&path).unwrap().probe_held().unwrap().is_empty());
    let output = Command::new(env!("CARGO_BIN_EXE_mgate")).output().unwrap();
    assert_eq!(output.status.code(), Some(USAGE_EXIT));
    assert_eq!(String::from_utf8(output.stderr).unwrap().trim_end(), USAGE);
}
