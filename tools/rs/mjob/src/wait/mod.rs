//! `mwait`, the one wait on a run (docs/BUILDER.md "Every wait ends by itself", tools/rs/README.md "mwait"). It
//! watches a run's log and pid every [`POLL`] and ends on exactly one of three exits, each with its own code and one
//! stdout line:
//!
//! 1. the log has a line starting with `DONE exit ` ([`DONE_CODE`]), followed by the log's grouped FAIL lines (as in
//!    mjob's report, at most [`FAIL_GROUPS_SHOWN`]);
//! 2. the pid is gone with no DONE line ([`ENDED_CODE`]);
//! 3. the deadline passed ([`DEADLINE_CODE`]), saying whether the run is queued for a lock (naming it) or running.
//!
//! It never stops the run. A bad command line is [`USAGE_CODE`]; a log or pid that can't be read is [`ERROR_CODE`].
//!
//! - [`args`]: the command line;
//! - [`tail`]: the log, read as it grows;
//! - [`state`]: a run's state at the deadline.

pub mod args;
pub mod state;
pub mod tail;

use std::fmt;
use std::io::{self, Write};
use std::path::Path;
use std::thread;
use std::time::{Duration, Instant};

use common::deadline::Deadline;
use common::process::pid_alive;
use common::runlog::DONE_PREFIX;
use common::status;

use crate::report::{self, Group};
use crate::runner::LOG_PREFIX;
use state::{RunState, run_state};
use tail::LogTail;

/// The exit code when the log's DONE line was found, whatever the run's own exit code.
pub const DONE_CODE: i32 = 0;
/// The exit code of a bad command line.
pub const USAGE_CODE: i32 = 2;
/// The exit code when the run's pid is gone and its log has no DONE line.
pub const ENDED_CODE: i32 = 3;
/// The exit code when the deadline passed first.
pub const DEADLINE_CODE: i32 = 4;
/// The exit code when the log or the pid couldn't be read.
pub const ERROR_CODE: i32 = 1;
/// How often the log, the pid and the clock are checked.
pub const POLL: Duration = Duration::from_secs(2);
/// How long after the pid is first seen gone the log is read once more before the wait ends without DONE: a shell
/// job's `echo "DONE exit $?" >> <log>` runs just after the noted process exits.
pub const ENDED_GRACE: Duration = Duration::from_secs(1);
/// The most FAIL groups printed after the DONE line.
pub const FAIL_GROUPS_SHOWN: usize = 20;
/// Starts every line mwait prints.
pub const PREFIX: &str = "mwait: ";
/// The ended line's text around the pid: `ended without DONE: pid <pid> is gone`.
const ENDED_TEXT: &str = "ended without DONE: pid";
const GONE_TEXT: &str = "is gone";
/// The deadline line's text around the deadline: `deadline <d> passed; the run is <state>`.
const DEADLINE_TEXT: &str = "deadline";
const PASSED_TEXT: &str = "passed; the run is";
/// The line after the shown FAIL groups: `and <n> more distinct FAIL lines in the log`.
const MORE_TEXT: &str = "and";
const MORE_FAILS_TEXT: &str = "more distinct FAIL lines in the log";
/// Starts an I/O error's message.
const ERROR_TEXT: &str = "error:";

/// How the wait checks: its poll interval and the grace after the pid is gone (tests pass short ones).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Options {
    /// Between checks ([`POLL`]).
    pub poll: Duration,
    /// After the pid is first seen gone ([`ENDED_GRACE`]).
    pub ended_grace: Duration,
}

impl Default for Options {
    fn default() -> Self {
        Self {
            poll: POLL,
            ended_grace: ENDED_GRACE,
        }
    }
}

/// How a wait ended.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Outcome {
    /// The log's DONE line: the run's exit code text, and the log's grouped FAIL lines.
    Done {
        /// The text after `DONE exit `.
        code: String,
        /// The log's FAIL lines grouped as in mjob's report.
        groups: Vec<Group>,
    },
    /// The pid is gone and the log has no DONE line.
    Ended,
    /// The deadline passed; the run's state then.
    Deadline(RunState),
}

impl Outcome {
    /// The exit code of this end.
    pub fn exit_code(&self) -> i32 {
        match self {
            Self::Done { .. } => DONE_CODE,
            Self::Ended => ENDED_CODE,
            Self::Deadline(_) => DEADLINE_CODE,
        }
    }
}

/// Why mwait couldn't wait.
#[derive(Debug)]
pub enum WaitError {
    /// A bad command line, with the reason.
    Usage(String),
    /// The log or the pid couldn't be read.
    Io(io::Error),
}

impl WaitError {
    /// The exit code of this error.
    pub fn exit_code(&self) -> i32 {
        match self {
            Self::Usage(_) => USAGE_CODE,
            Self::Io(_) => ERROR_CODE,
        }
    }
}

impl fmt::Display for WaitError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Usage(reason) => f.write_str(reason),
            Self::Io(error) => write!(f, "{ERROR_TEXT} {error}"),
        }
    }
}

impl std::error::Error for WaitError {}

impl From<io::Error> for WaitError {
    fn from(error: io::Error) -> Self {
        Self::Io(error)
    }
}

/// Waits on the run `pid` whose log is `log` until its DONE line, its exit or `deadline`. Each check probes the pid,
/// reads the log's new bytes, then tests DONE, the pid and the clock in that order, so DONE wins when several hold.
/// The run's status file is read only at the deadline.
pub fn wait(log: &Path, pid: u32, deadline: Deadline, options: Options) -> Result<Outcome, WaitError> {
    wait_with(log, pid, deadline, options, thread::sleep)
}

/// [`wait`], pausing with `pause` (for the poll and the grace) instead of [`thread::sleep`]: a test passes one that
/// acts when asked for a pause, so what happens during the grace is an event, not a race against it.
pub fn wait_with(
    log: &Path,
    pid: u32,
    deadline: Deadline,
    options: Options,
    mut pause: impl FnMut(Duration),
) -> Result<Outcome, WaitError> {
    let start = Instant::now();
    let mut tail = LogTail::new(log);
    loop {
        let alive = pid_alive(pid)?;
        tail.read_new()?;
        if tail.done().is_some() {
            return Ok(done(&tail));
        }
        if !alive {
            pause(options.ended_grace);
            tail.read_new()?;
            tail.finish();
            return Ok(if tail.done().is_some() {
                done(&tail)
            } else {
                Outcome::Ended
            });
        }
        let left = deadline.duration().saturating_sub(start.elapsed());
        if left.is_zero() {
            let status = status::read(log).ok();
            return Ok(Outcome::Deadline(run_state(tail.queued(), status.as_ref())));
        }
        pause(options.poll.min(left));
    }
}

fn done(tail: &LogTail) -> Outcome {
    let groups = report::group(tail.fails().iter().map(String::as_str), |line| {
        line.starts_with(LOG_PREFIX)
    });
    Outcome::Done {
        code: tail.done().unwrap_or_default().to_owned(),
        groups,
    }
}

/// Prints the outcome's lines to `out`: its one line, then for DONE the FAIL totals and at most
/// [`FAIL_GROUPS_SHOWN`] groups, with a count of those not shown.
pub fn print(out: &mut dyn Write, outcome: &Outcome, log: &Path, pid: u32, deadline: Deadline) -> io::Result<()> {
    let log = log.display();
    match outcome {
        Outcome::Done { code, groups } => {
            writeln!(out, "{PREFIX}{DONE_PREFIX}{code} ({log})")?;
            if !groups.is_empty() {
                writeln!(out, "{}", report::totals_line(groups))?;
            }
            for group in groups.iter().take(FAIL_GROUPS_SHOWN) {
                writeln!(out, "{}", report::group_line(group))?;
            }
            let hidden = groups.len().saturating_sub(FAIL_GROUPS_SHOWN);
            if hidden > 0 {
                writeln!(out, "{PREFIX}{MORE_TEXT} {hidden} {MORE_FAILS_TEXT}")?;
            }
        }
        Outcome::Ended => writeln!(out, "{PREFIX}{ENDED_TEXT} {pid} {GONE_TEXT} ({log})")?,
        Outcome::Deadline(state) => {
            writeln!(out, "{PREFIX}{DEADLINE_TEXT} {deadline} {PASSED_TEXT} {state} ({log})")?;
        }
    }
    out.flush()
}
