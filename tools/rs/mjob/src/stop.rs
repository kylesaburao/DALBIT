//! A job's stop (docs/BUILDER.md "Heavy runs" item 4, "A stop takes the whole tree"). [`Stop::trap`] makes SIGTERM
//! and SIGINT set a flag through signal-hook's safe API, so neither ends mjob at once; the runner reads the flag
//! ([`Stop::signal`]) and ends the check's process group ([`end_group`]): SIGTERM, then SIGKILL after [`STOP_GRACE`],
//! each sent by running `kill`, as this crate has no unsafe code and no libc.

use std::io;
use std::process::{Child, Command, ExitStatus, Stdio};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;
use std::time::{Duration, Instant};

use signal_hook::consts::{SIGINT, SIGTERM};
use signal_hook::flag;

/// The signals that stop a job.
pub const STOP_SIGNALS: [i32; 2] = [SIGTERM, SIGINT];
/// The check's group's time to end on SIGTERM before it gets SIGKILL: longer than run_suites.py's and seoul_fork.py's
/// `STOP_GRACE_S`, so a check that ends its own tree on SIGTERM finishes that first.
pub const STOP_GRACE: Duration = Duration::from_secs(10);
/// How often a running check, or a stopping one, is looked at.
pub const STOP_POLL: Duration = Duration::from_millis(100);
/// The program that sends the signals.
const KILL: &str = "kill";
/// `kill`'s arguments: the signals, the probe that only checks the group, the end of its options, and the prefix that
/// makes a number a process group.
const KILL_TERM: &str = "-TERM";
const KILL_KILL: &str = "-KILL";
const KILL_PROBE: &str = "-0";
const KILL_END_OF_OPTIONS: &str = "--";
const KILL_GROUP_PREFIX: &str = "-";
/// The flag's value while no signal has come.
const NO_SIGNAL: usize = 0;

/// The signal that stopped the job, if one has come; clones share it.
#[derive(Clone, Debug, Default)]
pub struct Stop {
    received: Arc<AtomicUsize>,
}

impl Stop {
    /// A stop no signal has set.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Makes each of [`STOP_SIGNALS`] set this stop to its number for the rest of the process, in place of its
    /// default action.
    ///
    /// # Errors
    /// When signal-hook can't register a handler.
    pub fn trap(&self) -> io::Result<()> {
        for signal in STOP_SIGNALS {
            let value = usize::try_from(signal).map_err(io::Error::other)?;
            flag::register_usize(signal, Arc::clone(&self.received), value)?;
        }
        Ok(())
    }

    /// The signal that stopped the job, or `None`.
    #[must_use]
    pub fn signal(&self) -> Option<i32> {
        match self.received.load(Ordering::SeqCst) {
            NO_SIGNAL => None,
            value => i32::try_from(value).ok(),
        }
    }
}

/// Runs `kill <signal> -- -<group>`; whether it found the group.
fn kill_group(signal: &str, group: u32) -> io::Result<bool> {
    let status = Command::new(KILL)
        .args([signal, KILL_END_OF_OPTIONS, &format!("{KILL_GROUP_PREFIX}{group}")])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()?;
    Ok(status.success())
}

/// Whether `child` has exited and its group (which it leads) has no process left; reaps the child once.
fn ended(child: &mut Child, status: &mut Option<ExitStatus>) -> io::Result<bool> {
    if status.is_none() {
        *status = child.try_wait()?;
    }
    Ok(status.is_some() && !kill_group(KILL_PROBE, child.id())?)
}

/// Ends the group `child` leads (it was started with `process_group(0)`): SIGTERM, then SIGKILL when the child or any
/// process of its group is still alive after `grace`. Returns the child's exit status.
///
/// # Errors
/// When `kill` can't be run or the child can't be waited on.
pub fn end_group(child: &mut Child, grace: Duration) -> io::Result<ExitStatus> {
    let group = child.id();
    kill_group(KILL_TERM, group)?;
    let deadline = Instant::now() + grace;
    let mut status = None;
    while !ended(child, &mut status)? {
        if Instant::now() >= deadline {
            kill_group(KILL_KILL, group)?;
            break;
        }
        thread::sleep(STOP_POLL);
    }
    match status {
        Some(status) => Ok(status),
        None => child.wait(),
    }
}
