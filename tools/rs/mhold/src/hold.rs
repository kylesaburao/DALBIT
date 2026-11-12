//! `mhold slots`: holds a profile's slots from the machine pool while a command runs.

use std::ffi::OsString;
use std::fs::File;
use std::io;
use std::os::unix::process::ExitStatusExt;
use std::path::PathBuf;
use std::process::Command;

use common::machine_lock::{FULL_RUN_LOCK, POOL_FILE_ENV, Pool, held_slots};

use crate::caps::{Profile, child_env, plan};

/// Where `--quiet` sends the pool's waiting and taken lines.
const NULL_DEVICE: &str = "/dev/null";
/// A command killed by a signal exits with this plus the signal's number, as a shell reports it.
pub const SIGNAL_EXIT_BASE: i32 = 128;

/// What `mhold slots` runs.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Request {
    /// What the hold is for.
    pub profile: Profile,
    /// Drop the pool's waiting and taken lines (stdout otherwise).
    pub quiet: bool,
    /// The command and its arguments.
    pub command: Vec<OsString>,
}

/// Holds the request's slots ([`plan`]: none under an ancestor's), runs its command with [`child_env`] and returns
/// the command's exit code ([`SIGNAL_EXIT_BASE`] plus the signal when one killed it). The slots are freed when the
/// command ends, or by the OS if this process is killed. `lookup` reads the environment; the pool is
/// [`POOL_FILE_ENV`]'s path, else [`FULL_RUN_LOCK`], at the machine's pool size.
pub fn run(request: &Request, lookup: impl Fn(&str) -> Option<OsString>) -> io::Result<i32> {
    let (program, args) = request
        .command
        .split_first()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "no command to run"))?;
    let path = lookup(POOL_FILE_ENV).map_or_else(|| PathBuf::from(FULL_RUN_LOCK), PathBuf::from);
    let mut pool = Pool::new(path, None, 0)?;
    if request.quiet {
        pool = pool.with_output(File::options().write(true).open(NULL_DEVICE)?);
    }
    let plan = plan(request.profile.slots(), pool.size(), held_slots(&lookup));
    let _slots = pool.take_many(plan.take)?;
    let status = Command::new(program)
        .args(args)
        .envs(child_env(plan, std::process::id(), &lookup))
        .status()?;
    Ok(status
        .code()
        .unwrap_or_else(|| SIGNAL_EXIT_BASE + status.signal().unwrap_or(0)))
}
