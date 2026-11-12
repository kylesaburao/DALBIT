//! `mgate`, the crate's third binary: `mgate <command> [args...]` takes one of the gate's reserved slots
//! (`common::machine_lock::reserved_pool` beside the machine pool, waiting in turn behind other gates and printing the
//! pool's waiting line once when it has to), then runs the command with `MOONLIGHT_LOCK_HELD` set to its own pid, so
//! the command's first slot is the reserved one, and `MOONLIGHT_GATE_RESERVED` to the one reserved slot it holds, and
//! exits with the command's code. `tools/land.sh` runs the code-quality gate through it.
//!
//! The command runs in mgate's process group, stdin, stdout and stderr inherited: a signal to the group (land.sh's
//! stop) ends both, and the OS frees the slot with mgate.

use std::io;
use std::os::unix::process::ExitStatusExt;
use std::path::Path;
use std::process::{Command, ExitStatus};

use common::machine_lock::{GATE_RESERVED_ENV, held_env, reserved_pool};

use crate::runner::{SIGNAL_EXIT_BASE, STEP_FAILED_EXIT};

/// The binary's name, which starts its error lines.
pub const PROGRAM: &str = "mgate";
/// Printed on stderr when no command is given.
pub const USAGE: &str = "usage: mgate <command> [args...]";
/// The exit code of a call with no command.
pub const USAGE_EXIT: i32 = 2;
/// The reserved slots mgate holds for its command, passed in `GATE_RESERVED_ENV`.
pub const RESERVED_HELD: usize = 1;

/// Runs `command` (program, then its arguments) on one reserved slot of the gate's pool beside the machine pool at
/// `pool_path`, holding the slot until the command ends; its exit code, or [`SIGNAL_EXIT_BASE`] plus the signal that
/// killed it. An empty `command` is an `InvalidInput` error before any slot is taken.
pub fn run_on_reserved(pool_path: &Path, command: &[String]) -> io::Result<i32> {
    let (program, args) = command
        .split_first()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, USAGE))?;
    let pool = reserved_pool(pool_path)?;
    let _slot = pool.slot()?;
    let mut child = Command::new(program);
    child.args(args);
    held_env(&mut child);
    child.env(GATE_RESERVED_ENV, RESERVED_HELD.to_string());
    Ok(exit_code(child.status()?))
}

/// A finished command's exit code: its own, or [`SIGNAL_EXIT_BASE`] plus the signal that killed it.
fn exit_code(status: ExitStatus) -> i32 {
    match (status.code(), status.signal()) {
        (Some(code), _) => code,
        (None, Some(signal)) => SIGNAL_EXIT_BASE + signal,
        (None, None) => STEP_FAILED_EXIT,
    }
}
