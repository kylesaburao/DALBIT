//! `mjob run`: sets up a job's folder, log, status file and meta file, prints where they are, then runs the job's
//! steps ([`job`]) and ends its log and status. Everything the runner touches comes in through [`Config`] and
//! [`Request`], so tests pass their own check table, jobs root, pool and stop.
//!
//! A stop ([`Config::stop`], set by SIGTERM or SIGINT once `mjob` traps them) takes the whole tree: the check runs as
//! the leader of a process group of its own, and on a stop the runner ends that group ([`crate::stop::end_group`]),
//! starts no check that hasn't started, writes the report as far as the log goes, removes the worktree (unless
//! `--keep`), and ends the log on `DONE exit <SIGNAL_EXIT_BASE + the signal>` and the status on that done field.
//!
//! Check-ins (brief 63 item 2, `mcheck::checkin`, with [`Config::checkin`]): once the job's files are made, the job
//! checks in at each stage it writes to its status file: a start (task `mjob:<job id>`, its pid and log), a step per
//! stage (n of [`STEPS`]) and a done (`pass` on exit 0, else `fail`, with the job's sha when it resolved). The check
//! runs with the task in `MCHECK_TASK`, so a `run_suites --log` under it steps that task; under a parent task of its
//! own, mjob writes only `mjob: <stage>` steps of the parent's and passes the parent on. Nothing is printed for them.

mod job;

use std::io::{self, Write};
use std::num::NonZeroU64;
use std::path::{Path, PathBuf};

use common::deadline::{Deadline, SECONDS_PER_HOUR};
use common::jobs::{self, JobMeta, JobPaths, UNRESOLVED_SHA};
use common::runlog::{RunLog, wait_command};
use common::status::{StatusFile, unix_now};

use mcheck::checkin::{CheckIn, Identity, Settings};

use crate::checks::{Check, find};
use crate::git;
use crate::stop::Stop;
pub use job::LOG_PREFIX;
use job::{Job, NOTE_ERROR};

/// The status file's stage while the job's worktree is made.
pub const STAGE_WORKTREE: &str = "worktree";
/// While mjob takes its slots from the machine pool.
pub const STAGE_SLOTS: &str = "slots";
/// While the check runs.
pub const STAGE_RUN: &str = "run";
/// While the report is written.
pub const STAGE_REPORT: &str = "report";
/// While the worktree is removed.
pub const STAGE_CLEANUP: &str = "cleanup";
/// The number of stages, the status file's step count.
pub const STEPS: u32 = 5;
/// The stages, in order; a stage's step is its place in this list, from 1.
pub const STAGES: [&str; STEPS as usize] = [STAGE_WORKTREE, STAGE_SLOTS, STAGE_RUN, STAGE_REPORT, STAGE_CLEANUP];
/// The exit code of a job whose own step (not the check) failed: a bad ref, a worktree that wasn't made, a slot count
/// that wasn't read, a check that didn't start.
pub const STEP_FAILED_EXIT: i32 = 125;
/// Added to the signal number of a check killed by a signal, or of a signal that stopped the job, as the shell
/// reports it.
pub const SIGNAL_EXIT_BASE: i32 = 128;
/// The writer and the start's owner of a job's check-ins when `MCHECK_WRITER` isn't set.
pub const CHECKIN_WRITER: &str = "mjob";
/// The label on a job's steps under a parent task.
pub const CHECKIN_LABEL: &str = "mjob";
/// A job's own task id's kind: `mjob:<job id>`.
pub const CHECKIN_TASK_KIND: &str = "mjob";
/// The most job ids tried when jobs start in the same second on the same sha and check (`<id>-2`, `<id>-3`, ...).
pub const ID_ATTEMPTS: usize = 100;

/// The labels of the lines `mjob run` prints at once, each followed by its value.
pub const PRINT_JOB: &str = "job";
/// The log's path.
pub const PRINT_LOG: &str = "log";
/// The status file's path.
pub const PRINT_STATUS: &str = "status";
/// mjob's pid.
pub const PRINT_PID: &str = "pid";
/// The wait command ([`wait_command`]).
pub const PRINT_WAIT: &str = "wait";
/// Hours in the printed wait command's deadline ([`WAIT_DEADLINE`]).
const WAIT_DEADLINE_HOURS: u64 = 2;
/// The printed wait command's deadline: long enough for the longest check (a full suite or a Seoul check) and its
/// wait for the machine lock. A waiter that knows its check is shorter passes a shorter one.
pub const WAIT_DEADLINE: Deadline = Deadline::new(match NonZeroU64::new(WAIT_DEADLINE_HOURS * SECONDS_PER_HOUR) {
    Some(seconds) => seconds,
    None => NonZeroU64::MIN,
});

/// Where a run's files go and what it may run.
#[derive(Clone, Debug)]
pub struct Config<'a> {
    /// The folder mjob runs from; the job's repo is the one holding it.
    pub cwd: PathBuf,
    /// The jobs root ([`jobs::JOBS_ROOT`] on the machine).
    pub jobs_root: PathBuf,
    /// The machine pool's queue file (`machine_lock::FULL_RUN_LOCK` on the machine).
    pub pool_path: PathBuf,
    /// The pool's size, or `None` for `machine_lock::pool_size`.
    pub pool_size: Option<usize>,
    /// Slots inherited from mjob's parent (`machine_lock::inherited_slots`).
    pub inherited_slots: usize,
    /// The checks the run may name.
    pub checks: &'a [Check],
    /// Keep the job's worktree after the run.
    pub keep: bool,
    /// The job's stop: `mjob` traps SIGTERM and SIGINT into it ([`Stop::trap`]).
    pub stop: Stop,
    /// The check-ins' settings (`Settings::from_process` on the machine); `None` checks in nothing.
    pub checkin: Option<Settings>,
}

/// One `mjob run`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Request {
    /// The ref to run at.
    pub reference: String,
    /// The check's name.
    pub check: String,
    /// The check's extra arguments.
    pub args: Vec<String>,
}

/// Why a run did not start a job.
#[derive(Debug)]
pub enum RunError {
    /// The request names no check in the table, or its arguments don't fit the check. No job folder was made.
    Usage(String),
    /// The job's folder, log, status or meta file could not be made, so no DONE line could be written.
    Setup(io::Error),
}

impl std::fmt::Display for RunError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Usage(reason) => write!(f, "{reason}"),
            Self::Setup(error) => write!(f, "the job could not be set up: {error}"),
        }
    }
}

impl From<io::Error> for RunError {
    fn from(error: io::Error) -> Self {
        Self::Setup(error)
    }
}

/// A finished job.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Outcome {
    /// The job id.
    pub id: String,
    /// The job's files.
    pub paths: JobPaths,
    /// The job's exit code: the check's, or [`STEP_FAILED_EXIT`] when an mjob step failed.
    pub exit: i32,
}

/// Runs `request` under `config`: checks the request, sets up the job, prints its id, log, status, pid and wait
/// command to `out`, runs the steps, and ends the log on `DONE exit <code>` and then the status on its done field.
pub fn run(config: &Config<'_>, request: &Request, out: &mut dyn Write) -> Result<Outcome, RunError> {
    let check = find(config.checks, &request.check)
        .ok_or_else(|| RunError::Usage(format!("no check named {:?} (mjob checks lists them)", request.check)))?;
    if let Some(reason) = check.args_error(&request.args) {
        return Err(RunError::Usage(reason));
    }
    let started = unix_now()?;
    let resolved =
        git::toplevel(&config.cwd).and_then(|repo| git::resolve(&repo, &request.reference).map(|sha| (repo, sha)));
    let sha = resolved
        .as_ref()
        .map_or(UNRESOLVED_SHA, |(_, sha)| sha.as_str())
        .to_owned();
    let (id, dir) = make_job_dir(&config.jobs_root, &jobs::job_id(started, &sha, check.name)?)?;
    let paths = JobPaths::new(&dir);
    let log = RunLog::create(&paths.log)?;
    let status = match StatusFile::new(&paths.log, STEPS) {
        Ok(status) => status,
        Err(error) => return Err(abandon(log, None, error)),
    };
    let repo = resolved
        .as_ref()
        .map_or(config.cwd.as_path(), |(repo, _)| repo.as_path());
    let meta = JobMeta {
        id: id.clone(),
        sha,
        reference: request.reference.clone(),
        check: check.name.to_owned(),
        args: request.args.clone(),
        repo: repo.to_string_lossy().into_owned(),
        cwd: config.cwd.to_string_lossy().into_owned(),
        pid: std::process::id(),
        started,
    };
    if let Err(error) = std::fs::write(&paths.meta, meta.to_string()).and_then(|()| print_start(out, &id, &paths)) {
        return Err(abandon(log, Some(status), error));
    }
    let checkin = begin_checkin(config, &meta, &paths);
    let job = Job::new(config, check, request, meta, paths.clone(), log, status).with_checkin(checkin);
    let exit = job.run(resolved)?;
    Ok(Outcome { id, paths, exit })
}

/// The job's check-ins, when the config asks for them and they start.
fn begin_checkin(config: &Config<'_>, meta: &JobMeta, paths: &JobPaths) -> Option<CheckIn> {
    let settings = config.checkin.clone()?;
    let task = format!("{CHECKIN_TASK_KIND}:{}", meta.id);
    let short = meta.sha.get(..jobs::SHORT_SHA_LEN).unwrap_or(&meta.sha);
    let mut title = format!("{CHECKIN_LABEL} {}", meta.check);
    for arg in &meta.args {
        title.push(' ');
        title.push_str(arg);
    }
    title.push_str(&format!(" at {short}"));
    let identity = Identity {
        default_writer: CHECKIN_WRITER,
        label: CHECKIN_LABEL,
        task: &task,
        title: &title,
        log: Some(&paths.log),
        cwd: &config.cwd,
    };
    CheckIn::begin(settings, &identity)
}

/// Makes the job's folder under `root` and returns its id and path: `<base>`, or `<base>-<n>` when a job of the same
/// second, sha and check has it.
pub fn make_job_dir(root: &Path, base: &str) -> io::Result<(String, PathBuf)> {
    std::fs::create_dir_all(root)?;
    for attempt in 1..=ID_ATTEMPTS {
        let id = if attempt == 1 {
            base.to_owned()
        } else {
            format!("{base}{}{attempt}", jobs::ID_SEPARATOR)
        };
        let dir = root.join(&id);
        match std::fs::create_dir(&dir) {
            Ok(()) => return Ok((id, dir)),
            Err(error) if error.kind() == io::ErrorKind::AlreadyExists => {}
            Err(error) => return Err(error),
        }
    }
    Err(io::Error::new(
        io::ErrorKind::AlreadyExists,
        format!("{ID_ATTEMPTS} job folders named {base} exist"),
    ))
}

/// Ends a job whose setup failed after its log was made: the error as one log line, then `DONE exit` with
/// [`STEP_FAILED_EXIT`] and the status's done field when there is a status, so the log never loses its end line.
/// Returns the setup error; a failure while ending goes to stderr.
fn abandon(mut log: RunLog, status: Option<StatusFile>, error: io::Error) -> RunError {
    let line = format!("{LOG_PREFIX}{NOTE_ERROR}{error}");
    let ended = log
        .line(&line)
        .and_then(|()| log.finish(STEP_FAILED_EXIT))
        .and_then(|()| status.map_or(Ok(()), |mut status| status.done(STEP_FAILED_EXIT)));
    if let Err(end_error) = ended {
        eprintln!("{line} (ending the job failed: {end_error})");
    }
    RunError::Setup(error)
}

/// Prints the job's id, log, status, pid and wait command, one labelled line each, and flushes.
fn print_start(out: &mut dyn Write, id: &str, paths: &JobPaths) -> io::Result<()> {
    let pid = std::process::id();
    writeln!(out, "{PRINT_JOB} {id}")?;
    writeln!(out, "{PRINT_LOG} {}", paths.log.display())?;
    writeln!(out, "{PRINT_STATUS} {}", paths.status.display())?;
    writeln!(out, "{PRINT_PID} {pid}")?;
    writeln!(out, "{PRINT_WAIT} {}", wait_command(&paths.log, pid, WAIT_DEADLINE))?;
    out.flush()
}
