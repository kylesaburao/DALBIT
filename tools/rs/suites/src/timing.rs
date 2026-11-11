//! A run's progress and per-suite times beside its log (`--log <path>`), never on stdout, so the lines stay the
//! Python's:
//!
//! - `<log>.status` (common's status format): the stage (`lock` while the full-suite lock and the keys are taken, then
//!   `suites, last <name> <s>s, slot wait <w>s` as each suite ends), step k of n suites done, and `done exit <code>`
//!   at the end, a stop's included;
//! - `<log>.times`: one tab-separated line per suite as it ends ([`TIMES_HEADER`]): its name, `run` or `hit`, its
//!   seconds, the seconds its slot took to come, its verdict, its result key (or `-`) and a short hash of its printed
//!   lines (what the replay compares).
//!
//! Each status change is also a check-in when one was attached ([`Timing::check_in`], [`crate::checkin`]).

use std::fs::{File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::{Mutex, MutexGuard, PoisonError};

use cache::Fingerprint;
use common::status::StatusFile;

use crate::checkin::RunCheckIn;
use crate::outcome::Outcome;

/// The times file's suffix after the log's path.
pub const TIMES_SUFFIX: &str = ".times";
/// The times file's first line.
pub const TIMES_HEADER: &str = "# suite\tsource\tseconds\tslot_wait\toutcome\tkey\tlines";
/// A suite that ran, and one whose verdict came from the cache.
pub const SOURCE_RUN: &str = "run";
/// A suite whose verdict came from the cache.
pub const SOURCE_HIT: &str = "hit";
/// The key column of a suite with no key.
pub const NO_KEY: &str = "-";
/// The full-suite lock's stage.
pub const STAGE_LOCK: &str = "lock";
/// The suites' stage, with the last suite's time.
const STAGE_SUITES: &str = "suites, last {name} {seconds}s, slot wait {wait}s";
/// Starts this tool's warnings on stderr.
const WARN_PREFIX: &str = "run_suites: ";

/// One suite's line in the times file.
#[derive(Debug, Clone)]
pub struct SuiteTime<'a> {
    /// Its name.
    pub name: &'a str,
    /// [`SOURCE_RUN`] or [`SOURCE_HIT`].
    pub source: &'a str,
    /// Its seconds.
    pub seconds: f64,
    /// Its slot's wait.
    pub slot_wait: f64,
    /// Its verdict.
    pub outcome: Outcome,
    /// Its result key.
    pub key: Option<Fingerprint>,
    /// Its printed lines.
    pub lines: &'a [String],
}

/// What the run writes beside its log; nothing without `--log`.
#[derive(Debug)]
struct Inner {
    status: StatusFile,
    times: File,
    done: u32,
    checkin: Option<RunCheckIn>,
}

/// The run's status and times files.
#[derive(Debug, Default)]
pub struct Timing {
    inner: Mutex<Option<Inner>>,
}

fn warn(error: &io::Error) {
    let _ = writeln!(io::stderr(), "{WARN_PREFIX}the status or times file: {error}");
}

/// The short hash of a suite's printed lines.
pub fn lines_hash(lines: &[String]) -> String {
    Fingerprint::of_bytes(lines.join("\n").as_bytes()).short()
}

impl Timing {
    /// Nothing written (no `--log`).
    pub fn none() -> Self {
        Self::default()
    }

    /// Writes beside `log`: the status file for `suites` suites and a fresh times file.
    ///
    /// # Errors
    /// When either file can't be written.
    pub fn beside(log: &Path, suites: usize) -> io::Result<Self> {
        let total = u32::try_from(suites).map_err(io::Error::other)?;
        let mut path = log.as_os_str().to_owned();
        path.push(TIMES_SUFFIX);
        let mut times = OpenOptions::new()
            .create(true)
            .write(true)
            .truncate(true)
            .open(PathBuf::from(path))?;
        writeln!(times, "{TIMES_HEADER}")?;
        Ok(Self {
            inner: Mutex::new(Some(Inner {
                status: StatusFile::new(log, total)?,
                times,
                done: 0,
                checkin: None,
            })),
        })
    }

    fn inner(&self) -> MutexGuard<'_, Option<Inner>> {
        self.inner.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// When the status file is written (`--log`), the started time it records (unix seconds) and its step count.
    pub fn started_and_steps(&self) -> Option<(u64, u32)> {
        self.inner()
            .as_ref()
            .map(|inner| (inner.status.status().started, inner.status.status().steps))
    }

    /// Attaches the run's check-ins: every later stage, suite end and done checks in too.
    pub fn check_in(&self, checkin: RunCheckIn) {
        if let Some(inner) = self.inner().as_mut() {
            inner.checkin = Some(checkin);
        }
    }

    /// Sets the status's stage.
    pub fn stage(&self, name: &str) {
        if let Some(inner) = self.inner().as_mut() {
            if let Err(e) = inner.status.stage(name) {
                warn(&e);
            }
            let (done, steps) = (inner.done, inner.status.status().steps);
            if let Some(checkin) = inner.checkin.as_mut() {
                checkin.step(name, done, steps);
            }
        }
    }

    /// Records one suite's end.
    pub fn suite(&self, t: &SuiteTime<'_>) {
        let mut guard = self.inner();
        let Some(inner) = guard.as_mut() else { return };
        inner.done += 1;
        let key = t.key.map_or_else(|| NO_KEY.to_owned(), |k| k.to_hex());
        let line = format!(
            "{}\t{}\t{:.3}\t{:.3}\t{}\t{key}\t{}",
            t.name,
            t.source,
            t.seconds,
            t.slot_wait,
            t.outcome.as_str(),
            lines_hash(t.lines)
        );
        let stage = STAGE_SUITES
            .replace("{name}", t.name)
            .replace("{seconds}", &format!("{:.1}", t.seconds))
            .replace("{wait}", &format!("{:.1}", t.slot_wait));
        let done = inner.done;
        let result = writeln!(inner.times, "{line}")
            .and_then(|()| inner.status.stage(&stage))
            .and_then(|()| inner.status.step(done));
        if let Err(e) = result {
            warn(&e);
        }
        let steps = inner.status.status().steps;
        if let Some(checkin) = inner.checkin.as_mut() {
            checkin.step(&stage, done, steps);
        }
    }

    /// Marks the run done with its exit code; the check-ins end after the status file, so the done waits on nothing
    /// a status reader needs.
    pub fn done(&self, code: i32) {
        if let Some(inner) = self.inner().as_mut() {
            if let Err(e) = inner.status.done(code) {
                warn(&e);
            }
            if let Some(checkin) = inner.checkin.as_mut() {
                checkin.done(code);
            }
        }
    }
}
