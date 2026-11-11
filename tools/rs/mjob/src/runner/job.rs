//! A job's steps after its setup: the worktree at its sha, the slots, the check, the report and the cleanup, each a
//! stage of its status file. A failed step is written to the log as one line and ends the steps; the report and the
//! cleanup still run, and the log and status always end ([`Job::run`]).

use std::os::unix::process::ExitStatusExt;
use std::path::PathBuf;
use std::process::{Command, ExitStatus, Stdio};
use std::time::Instant;

use common::jobs::{JobMeta, JobPaths};
use common::machine_lock::{Pool, Slot, held_env};
use common::runlog::RunLog;
use common::status::StatusFile;

use super::{
    Config, Request, SIGNAL_EXIT_BASE, STAGE_CLEANUP, STAGE_REPORT, STAGE_RUN, STAGE_SLOTS, STAGE_WORKTREE, STAGES,
    STEP_FAILED_EXIT,
};
use crate::checks::{Check, ROOT_DIR, Slots};
use crate::{git, report, workers};

/// Starts each of mjob's own log lines; the report does not count them.
pub const LOG_PREFIX: &str = "mjob: ";
/// Starts the log line of a failed step.
pub const NOTE_ERROR: &str = "error: ";
/// Log line pieces.
const NOTE_START: &str = "job";
const NOTE_WORKTREE: &str = "worktree";
const NOTE_AT: &str = "at";
const NOTE_KEPT: &str = "kept worktree";
const NOTE_REMOVED: &str = "removed worktree";
const NOTE_SLOTS: &str = "holding slots:";
const NOTE_CLAMPED: &str = "slots asked exceed the pool's size; holding the pool's size:";
const NOTE_RUN: &str = "running in";
const NOTE_EXIT: &str = "check ended: exit";
const NOTE_REPORT: &str = "report";
/// What a job's error line says when the check was killed by a signal.
const NOTE_SIGNAL: &str = "the check was killed by signal";

/// A step's failure, as its one log line.
type StepResult<T> = Result<T, String>;

/// A job being run.
pub(super) struct Job<'a> {
    config: &'a Config<'a>,
    check: &'a Check,
    request: &'a Request,
    meta: JobMeta,
    paths: JobPaths,
    log: RunLog,
    status: StatusFile,
    started: Instant,
    /// The repo the worktree was added to, once it was.
    worktree_repo: Option<PathBuf>,
}

impl<'a> Job<'a> {
    pub(super) fn new(
        config: &'a Config<'a>,
        check: &'a Check,
        request: &'a Request,
        meta: JobMeta,
        paths: JobPaths,
        log: RunLog,
        status: StatusFile,
    ) -> Self {
        Self {
            config,
            check,
            request,
            meta,
            paths,
            log,
            status,
            started: Instant::now(),
            worktree_repo: None,
        }
    }

    /// Runs the steps with the resolved repo and sha (or why they didn't resolve), writes the report, cleans up,
    /// then ends the log on its DONE line and the status on its done field, in that order. Returns the exit code.
    pub(super) fn run(mut self, resolved: Result<(PathBuf, String), String>) -> std::io::Result<i32> {
        self.note(&format!("{NOTE_START} {}", self.meta.id));
        let mut exit = match self.steps(resolved) {
            Ok(code) => code,
            Err(reason) => self.failed(&reason, 0),
        };
        if let Err(reason) = self.enter(STAGE_REPORT).and_then(|()| self.write_report(exit)) {
            exit = self.failed(&reason, exit);
        }
        if let Err(reason) = self.enter(STAGE_CLEANUP).and_then(|()| self.cleanup()) {
            exit = self.failed(&reason, exit);
        }
        let mut status = self.status;
        self.log.finish(exit)?;
        status.done(exit)?;
        Ok(exit)
    }

    /// Writes `reason` as the job's error line and returns the exit code it leaves: `exit` when already non-zero,
    /// else [`STEP_FAILED_EXIT`].
    fn failed(&mut self, reason: &str, exit: i32) -> i32 {
        self.note(&format!("{NOTE_ERROR}{reason}"));
        if exit == 0 { STEP_FAILED_EXIT } else { exit }
    }

    /// Writes one of mjob's own lines to the log; when the log can't take it, to stderr.
    fn note(&mut self, text: &str) {
        let line = format!("{LOG_PREFIX}{text}");
        if let Err(error) = self.log.line(&line) {
            eprintln!("{line} (the log write failed: {error})");
        }
    }

    /// Moves the status to `stage` and its step.
    fn enter(&mut self, stage: &str) -> StepResult<()> {
        let index = STAGES
            .iter()
            .position(|name| *name == stage)
            .ok_or_else(|| format!("no stage named {stage}"))?;
        let step = u32::try_from(index + 1).map_err(|error| error.to_string())?;
        self.status.stage(stage).map_err(|error| error.to_string())?;
        self.status.step(step).map_err(|error| error.to_string())
    }

    /// The worktree, slots and run stages; the check's exit code.
    fn steps(&mut self, resolved: Result<(PathBuf, String), String>) -> StepResult<i32> {
        self.enter(STAGE_WORKTREE)?;
        let (repo, sha) = resolved?;
        git::worktree_add(&repo, &self.paths.worktree, &sha)?;
        self.worktree_repo = Some(repo);
        let worktree = self.paths.worktree.display().to_string();
        self.note(&format!("{NOTE_WORKTREE} {worktree} {NOTE_AT} {sha}"));
        self.status.sources_loaded().map_err(|error| error.to_string())?;

        self.enter(STAGE_SLOTS)?;
        let pool = Pool::new(
            &self.config.pool_path,
            self.config.pool_size,
            self.config.inherited_slots,
        )
        .and_then(|pool| Ok(pool.with_output(self.log.writer()?)))
        .map_err(|error| error.to_string())?;
        let count = self.slot_count(pool.size())?;
        let mut slots: Vec<Slot> = Vec::with_capacity(count);
        for _ in 0..count {
            slots.push(pool.take().map_err(|error| error.to_string())?);
        }
        self.note(&format!("{NOTE_SLOTS} {count}"));

        self.enter(STAGE_RUN)?;
        let result = self.run_check(count > 0);
        for slot in slots {
            if let Err(error) = pool.release(slot) {
                self.note(&format!("{NOTE_ERROR}{error}"));
            }
        }
        result
    }

    /// The slots to hold, at most the pool's `size` (a taker of more than the pool would wait forever).
    fn slot_count(&mut self, size: usize) -> StepResult<usize> {
        let count = match self.check.slots {
            Slots::Fixed(count) => count,
            Slots::FromFile { file, name } => workers::read_constant(&self.paths.worktree.join(file), name)?,
        };
        if count > size {
            self.note(&format!("{NOTE_CLAMPED} {count} > {size}"));
            return Ok(size);
        }
        Ok(count)
    }

    /// Runs the check in the worktree, its output into the log, stdin null; `held` passes the held slots on.
    fn run_check(&mut self, held: bool) -> StepResult<i32> {
        let argv = self.check.argv(&self.paths.dir, &self.request.args);
        let (program, args) = argv.split_first().ok_or("the check's command is empty")?;
        let dir = if self.check.workdir == ROOT_DIR {
            self.paths.worktree.clone()
        } else {
            self.paths.worktree.join(self.check.workdir)
        };
        self.note(&format!("{NOTE_RUN} {}: {}", dir.display(), argv.join(" ")));
        let stdout = self.log.writer().map_err(|error| error.to_string())?;
        let stderr = self.log.writer().map_err(|error| error.to_string())?;
        let mut command = Command::new(program);
        command
            .args(args)
            .current_dir(&dir)
            .stdin(Stdio::null())
            .stdout(stdout)
            .stderr(stderr);
        if held {
            held_env(&mut command);
        }
        let status = command
            .status()
            .map_err(|error| format!("{program} did not start: {error}"))?;
        let code = exit_code(status);
        if let Some(signal) = status.signal() {
            self.note(&format!("{NOTE_SIGNAL} {signal}"));
        }
        self.note(&format!("{NOTE_EXIT} {code}"));
        Ok(code)
    }

    /// Writes the grouped report of the log so far, with `exit`.
    fn write_report(&mut self, exit: i32) -> StepResult<()> {
        let bytes = std::fs::read(&self.paths.log).map_err(|error| error.to_string())?;
        let text = String::from_utf8_lossy(&bytes);
        let groups = report::group(text.lines(), |line| line.starts_with(LOG_PREFIX));
        let header = report::Header {
            id: &self.meta.id,
            check: &self.meta.check,
            args: &self.meta.args,
            sha: &self.meta.sha,
            exit,
            elapsed: self.started.elapsed().as_secs(),
        };
        std::fs::write(&self.paths.report, report::render(&header, &groups)).map_err(|error| error.to_string())?;
        let path = self.paths.report.display().to_string();
        self.note(&format!("{NOTE_REPORT} {path}"));
        Ok(())
    }

    /// Removes the worktree and prunes, unless the run keeps it or none was added.
    fn cleanup(&mut self) -> StepResult<()> {
        let Some(repo) = self.worktree_repo.take() else {
            return Ok(());
        };
        let worktree = self.paths.worktree.display().to_string();
        if self.config.keep {
            self.note(&format!("{NOTE_KEPT} {worktree}"));
            return Ok(());
        }
        git::worktree_remove(&repo, &self.paths.worktree)?;
        self.note(&format!("{NOTE_REMOVED} {worktree}"));
        Ok(())
    }
}

/// A finished check's exit code: its own, or [`SIGNAL_EXIT_BASE`] plus the signal that killed it.
fn exit_code(status: ExitStatus) -> i32 {
    match (status.code(), status.signal()) {
        (Some(code), _) => code,
        (None, Some(signal)) => SIGNAL_EXIT_BASE + signal,
        (None, None) => STEP_FAILED_EXIT,
    }
}
