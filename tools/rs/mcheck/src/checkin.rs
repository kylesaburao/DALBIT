//! Check-ins from inside another tool (brief 63 item 2): `run_suites` and `mjob` check in at each stage they write to
//! their `<log>.status`, in their own process (no mcheck process per event), with the binary's own journal write
//! ([`call::write`]) and delivery ([`deliver`]: the notify, then the self-flush when the server is down).
//!
//! A check-in never changes its tool's output or exit code: it prints nothing, every failure is dropped, and the events
//! are written and notified in order on a thread of their own, so a slow server never holds the tool up. Only
//! [`CheckIn::done`] waits, for the events still queued, each bounded by the notify's budget.
//!
//! **The parent scheme.** A tool that checks in passes its task to its children in [`PARENT_TASK_ENV`]
//! ([`CheckIn::child_env`]). A tool that finds that variable set starts no task of its own: it records its stages as
//! steps of the parent's task, each named `<label>: <stage>`, and its end as the step `<label>: done pass|fail`, with
//! no start and no done (the parent ends its own task). `land.sh` exports its `land:<branch>`, and `mjob` sets its
//! `mjob:<job id>` (or the parent it inherited) on the check it runs.

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::sync::mpsc::{self, Sender};
use std::thread::{self, JoinHandle};

use crate::call::{self, Env, WRITER_ENV, Written};
use crate::cli::{Caller, Kind, Outcome, Request, Start};
use crate::flush::{FLUSH_LOCK_ENV, FlushPaths, due};
use crate::names;
use crate::notify::{self, NOTIFY_BUDGET_ENV, NotifyError, SERVER_ADDR_ENV};
use crate::root::ROOT_ENV;

/// The environment variable that names the parent task a tool's check-ins go under.
pub const PARENT_TASK_ENV: &str = "MCHECK_TASK";
/// The mcheck binary a tool's self-flush starts, found on PATH (`tools/rs/README.md` "Installed binaries").
pub const SELF_FLUSH_PROGRAM: &str = "mcheck";
/// Joins a tool's label and its stage in a step under a parent task.
pub const LABEL_SEPARATOR: &str = ": ";
/// The stage of a tool's end under a parent task, before the result.
pub const DONE_STAGE: &str = "done";
/// The worker thread's name.
const WORKER_NAME: &str = "mcheck-checkin";

/// Where a written line goes after the journal: the dashboard's notify, then the self-flush when that failed.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Delivery {
    /// [`SERVER_ADDR_ENV`].
    pub addr: Option<String>,
    /// [`NOTIFY_BUDGET_ENV`].
    pub budget: Option<String>,
    /// [`FLUSH_LOCK_ENV`].
    pub flush_lock: Option<OsString>,
    /// The mcheck binary a failed notify starts as the self-flush; `None` starts none.
    pub self_flush: Option<OsString>,
}

impl Delivery {
    /// The process's environment, with `self_flush` as the self-flush's program.
    pub fn from_process(self_flush: Option<OsString>) -> Self {
        Self {
            addr: std::env::var(SERVER_ADDR_ENV).ok(),
            budget: std::env::var(NOTIFY_BUDGET_ENV).ok(),
            flush_lock: std::env::var_os(FLUSH_LOCK_ENV),
            self_flush,
        }
    }
}

/// Notifies the dashboard of `written`'s line within `delivery`'s budget.
pub fn notify_line(written: &Written, delivery: &Delivery) -> Result<u16, NotifyError> {
    notify::address(delivery.addr.as_deref()).and_then(|addr| {
        notify::budget(delivery.budget.as_deref()).and_then(|budget| notify::notify(addr, &written.line, budget))
    })
}

/// Starts the detached self-flush ([`due::spawn_self_flush`]) for `written`'s root when `delivery` names a
/// program; every failure is ignored.
pub fn self_flush(written: &Written, delivery: &Delivery) {
    if let Some(program) = &delivery.self_flush
        && let Ok(paths) = FlushPaths::new(&written.root, delivery.flush_lock.clone())
    {
        due::spawn_self_flush(&paths, program);
    }
}

/// [`notify_line`], then [`self_flush`] when the notify failed (the server is down). Returns the notify's result;
/// the caller ignores it.
pub fn deliver(written: &Written, delivery: &Delivery) -> Result<u16, NotifyError> {
    let notified = notify_line(written, delivery);
    if notified.is_err() {
        self_flush(written, delivery);
    }
    notified
}

/// What a tool's check-ins read from the environment; tests build their own.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Settings {
    /// [`ROOT_ENV`].
    pub root: Option<OsString>,
    /// [`WRITER_ENV`]: the writer and a start's owner, else the tool's default.
    pub writer: Option<String>,
    /// [`PARENT_TASK_ENV`].
    pub parent: Option<String>,
    /// Where each line goes after the journal.
    pub delivery: Delivery,
}

impl Settings {
    /// The process's environment, with [`SELF_FLUSH_PROGRAM`] as the self-flush.
    pub fn from_process() -> Self {
        Self {
            root: std::env::var_os(ROOT_ENV),
            writer: std::env::var(WRITER_ENV).ok(),
            parent: std::env::var(PARENT_TASK_ENV).ok(),
            delivery: Delivery::from_process(Some(OsString::from(SELF_FLUSH_PROGRAM))),
        }
    }
}

/// A tool's run, as its check-ins name it.
#[derive(Clone, Copy, Debug)]
pub struct Identity<'a> {
    /// The writer and owner when [`WRITER_ENV`] isn't set (the tool's name).
    pub default_writer: &'a str,
    /// The tool's label on its steps under a parent task.
    pub label: &'a str,
    /// The run's own task, when it has no parent.
    pub task: &'a str,
    /// The start's title.
    pub title: &'a str,
    /// The run's log.
    pub log: Option<&'a Path>,
    /// The run's working folder: the root is found from it.
    pub cwd: &'a Path,
}

/// One run's check-ins: a start (unless under a parent), steps, and an end.
#[derive(Debug)]
pub struct CheckIn {
    task: String,
    own: bool,
    label: String,
    total: u64,
    sender: Option<Sender<Request>>,
    worker: Option<JoinHandle<()>>,
}

/// The one-line value, or `None` (a value mcheck's command line would refuse is dropped, not sent).
fn line_text(value: &str) -> Option<String> {
    names::text(value, "").ok()
}

impl CheckIn {
    /// Starts the run's check-ins: under `settings.parent` when it is a task name, else its own task with a start
    /// (this process's pid, the log, the title). `None`, with nothing written, when the writer or the task isn't a
    /// name mcheck takes or the worker thread couldn't start.
    pub fn begin(settings: Settings, identity: &Identity<'_>) -> Option<Self> {
        let writer = settings
            .writer
            .as_deref()
            .filter(|writer| !writer.is_empty())
            .unwrap_or(identity.default_writer);
        let writer = names::writer(writer, WRITER_ENV).ok()?;
        let parent = settings.parent.as_deref().filter(|parent| !parent.is_empty());
        let own = parent.is_none();
        let task = names::task(parent.unwrap_or(identity.task), PARENT_TASK_ENV).ok()?;
        let pid = std::process::id();
        let caller = Caller {
            cwd: identity.cwd.to_path_buf(),
            host_pid: pid,
        };
        let start = own.then(|| Start {
            owner: writer.clone(),
            title: line_text(identity.title).unwrap_or_else(|| identity.label.to_owned()),
            pid: Some(pid),
            log: identity
                .log
                .map(|log| identity.cwd.join(log).to_string_lossy().into_owned()),
            expect_s: None,
            cwd: identity.cwd.to_string_lossy().into_owned(),
            branch: None,
            host_pid: pid,
        });
        let (sender, worker) = spawn_worker(writer, caller, settings.root, settings.delivery)?;
        let checkin = Self {
            task,
            own,
            label: identity.label.to_owned(),
            total: 0,
            sender: Some(sender),
            worker: Some(worker),
        };
        if let Some(start) = start {
            checkin.send(Kind::Start(start));
        }
        Some(checkin)
    }

    /// The task its events go under: its own, or the parent's.
    pub fn task(&self) -> &str {
        &self.task
    }

    /// True when the run has a task of its own (no parent).
    pub fn owns_task(&self) -> bool {
        self.own
    }

    /// The variable and value a child's environment gets, so its check-ins go under this run's task.
    pub fn child_env(&self) -> (&'static str, &str) {
        (PARENT_TASK_ENV, &self.task)
    }

    /// Stage `stage`, step `n` of `total` (under a parent, `<label>: <stage>`). Dropped when `total` is 0 or `n` is
    /// past it, as mcheck's step refuses them.
    pub fn step(&mut self, stage: &str, n: u64, total: u64) {
        if total == 0 || n > total {
            return;
        }
        self.total = total;
        let stage = if self.own {
            stage.to_owned()
        } else {
            format!("{}{LABEL_SEPARATOR}{stage}", self.label)
        };
        if let Some(stage) = line_text(&stage) {
            self.send(Kind::Step { stage, n, total });
        }
    }

    /// The run's end: its own task's done (with `sha` when it is one), or under a parent the step
    /// `<label>: done pass|fail` at the last step count. Then waits for the queued events; later calls do nothing.
    pub fn done(&mut self, pass: bool, sha: Option<&str>) {
        let result = if pass { Outcome::Pass } else { Outcome::Fail };
        if self.own {
            let sha = sha.and_then(|sha| names::sha(sha).ok());
            self.send(Kind::Done { result, sha });
        } else {
            let total = self.total.max(1);
            self.step(&format!("{DONE_STAGE} {}", result.as_str()), total, total);
        }
        self.finish();
    }

    /// Queues `kind` for the worker.
    fn send(&self, kind: Kind) {
        if let Some(sender) = &self.sender {
            let request = Request {
                writer: None,
                task: Some(self.task.clone()),
                kind,
            };
            // A worker that has ended takes nothing more; the event is dropped.
            let _ = sender.send(request);
        }
    }

    /// Closes the queue and waits for the worker to write and notify what it holds.
    fn finish(&mut self) {
        self.sender = None;
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
    }
}

impl Drop for CheckIn {
    fn drop(&mut self) {
        self.finish();
    }
}

/// Starts the worker that writes and delivers each queued request in order, as `writer` from `caller`.
fn spawn_worker(
    writer: String,
    caller: Caller,
    root: Option<OsString>,
    delivery: Delivery,
) -> Option<(Sender<Request>, JoinHandle<()>)> {
    let (sender, receiver) = mpsc::channel::<Request>();
    let env = Env { root, writer: None };
    let worker = thread::Builder::new()
        .name(WORKER_NAME.to_owned())
        .spawn(move || {
            for mut request in receiver {
                request.writer = Some(writer.clone());
                if let Ok(written) = call::write(request, &caller, &env) {
                    let _ = deliver(&written, &delivery);
                }
            }
        })
        .ok()?;
    Some((sender, worker))
}

/// The self-flush program of a [`Delivery`] read by the mcheck binary itself: its own executable.
pub fn own_program() -> Option<OsString> {
    std::env::current_exe().ok().map(PathBuf::into_os_string)
}
