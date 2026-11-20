//! `tablemeshes blender`: Blender under machine-pool slots. Every heavy Blender run of the table-mesh pipeline goes
//! through it, so the run takes its slots in one `Pool::take_many` call (the multi-slot rule,
//! `tools/rs/README.md` "common") and Blender gets `--threads` for the slots it holds.

use std::ffi::OsString;
use std::io;
use std::os::unix::process::ExitStatusExt;
use std::path::PathBuf;
use std::process::Command;

use common::machine_lock::{FULL_RUN_LOCK, POOL_FILE_ENV, Pool, held_slots};

use mhold::caps::{child_env, plan};

/// The slots a Blender run takes by default: a bake or a render uses every thread it is given, so this is the share of
/// the 32-slot pool (18 cores) one run may fill; a caller that wants more or fewer passes `--slots`.
pub const DEFAULT_BLENDER_SLOTS: usize = 4;

/// Blender 5.3's binary on this machine.
pub const BLENDER_PROGRAM: &str = "/Applications/Blender.app/Contents/MacOS/Blender";
/// Replaces [`BLENDER_PROGRAM`] when set (a test's stand-in program; the pipeline never sets it).
pub const PROGRAM_ENV: &str = "TABLEMESHES_BLENDER";
/// Blender's thread-count option.
pub const THREADS_FLAG: &str = "--threads";
/// A command killed by a signal exits with this plus the signal's number, as a shell reports it.
pub const SIGNAL_EXIT_BASE: i32 = 128;

/// What `tablemeshes blender` runs.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Request {
    /// The slots to take; [`DEFAULT_BLENDER_SLOTS`] when the command line gave none.
    pub slots: usize,
    /// Blender's own arguments, after the `--`.
    pub args: Vec<OsString>,
}

/// The binary a run starts: `lookup` of [`PROGRAM_ENV`], else [`BLENDER_PROGRAM`].
#[must_use]
pub fn program(lookup: impl Fn(&str) -> Option<OsString>) -> PathBuf {
    lookup(PROGRAM_ENV).map_or_else(|| PathBuf::from(BLENDER_PROGRAM), PathBuf::from)
}

/// Blender's arguments for a run: `--threads <threads>`, then the caller's.
#[must_use]
pub fn blender_args(threads: usize, args: &[OsString]) -> Vec<OsString> {
    let mut all = vec![OsString::from(THREADS_FLAG), OsString::from(threads.to_string())];
    all.extend(args.iter().cloned());
    all
}

/// The slots of a request with none named.
#[must_use]
pub fn default_slots() -> usize {
    DEFAULT_BLENDER_SLOTS
}

/// Takes the request's slots (none under an ancestor's), runs Blender with `--threads` for them and returns its exit
/// code ([`SIGNAL_EXIT_BASE`] plus the signal when one killed it). The slots are freed when Blender ends, or by the OS
/// if this process is killed. `lookup` reads the environment; the pool is [`POOL_FILE_ENV`]'s path, else
/// [`FULL_RUN_LOCK`], at the machine's pool size.
pub fn run(request: &Request, lookup: impl Fn(&str) -> Option<OsString>) -> io::Result<i32> {
    let path = lookup(POOL_FILE_ENV).map_or_else(|| PathBuf::from(FULL_RUN_LOCK), PathBuf::from);
    let pool = Pool::new(path, None, 0)?;
    let plan = plan(request.slots, pool.size(), held_slots(&lookup));
    let _slots = pool.take_many(plan.take)?;
    let status = Command::new(program(&lookup))
        .args(blender_args(plan.threads, &request.args))
        .envs(child_env(plan, std::process::id(), &lookup))
        .status()?;
    Ok(status
        .code()
        .unwrap_or_else(|| SIGNAL_EXIT_BASE + status.signal().unwrap_or(0)))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn threads_come_before_the_callers_arguments() {
        let args = [OsString::from("--background"), OsString::from("--")];
        assert_eq!(
            blender_args(4, &args),
            ["--threads", "4", "--background", "--"].map(OsString::from)
        );
    }

    #[test]
    fn the_program_is_blenders_unless_a_test_names_another() {
        assert_eq!(program(|_| None), PathBuf::from(BLENDER_PROGRAM));
        assert_eq!(
            program(|name| (name == PROGRAM_ENV).then(|| OsString::from("/bin/echo"))),
            PathBuf::from("/bin/echo")
        );
    }
}
