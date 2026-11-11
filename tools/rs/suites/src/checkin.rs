//! The run's check-ins (brief 63 item 2, `mcheck::checkin`): with `--log`, at each stage the run writes to
//! `<log>.status` ([`crate::timing`]) it checks in too: a start (its pid and log), a step per stage (`lock`, step 0 of
//! N, then `suites, last ...`, step k of N, the status file's own stage text), and a done (`pass` on exit 0, else
//! `fail`, with the commit checked out). Its task is [`task_id`], `suites:<pid>-<start's unix seconds>`; under a parent
//! task (`MCHECK_TASK`, set by `land.sh` or `mjob`) it writes only `run_suites: <stage>` steps of that task. Nothing
//! goes to stdout, stderr or the log, so the run's lines and exit code stay as they were.

use std::path::Path;

use mcheck::checkin::{CheckIn, Identity, Settings};

/// The writer and the start's owner when `MCHECK_WRITER` isn't set.
pub const DEFAULT_WRITER: &str = "run_suites";
/// The run's label on its steps under a parent task.
pub const LABEL: &str = "run_suites";
/// The task id's kind (`docs/BUILDER.md` "Reporting").
pub const TASK_KIND: &str = "suites";

/// The run's own task: `suites:<pid>-<started>`, one per run (a pid alone recurs over days).
pub fn task_id(pid: u32, started: u64) -> String {
    format!("{TASK_KIND}:{pid}-{started}")
}

/// The start's title.
pub fn title(suites: u32) -> String {
    format!("{LABEL}, {suites} suites")
}

/// A run's check-ins and the commit its done names.
#[derive(Debug)]
pub struct RunCheckIn {
    checkin: CheckIn,
    sha: Option<String>,
}

impl RunCheckIn {
    /// Starts the check-ins of the run in `root` logging to `log`, started at `started` (unix seconds), of `suites`
    /// suites, at the commit `sha`. `None` when they can't start (nothing is written then).
    pub fn begin(root: &Path, log: &Path, started: u64, suites: u32, sha: Option<String>) -> Option<Self> {
        let task = task_id(std::process::id(), started);
        let title = title(suites);
        let identity = Identity {
            default_writer: DEFAULT_WRITER,
            label: LABEL,
            task: &task,
            title: &title,
            log: Some(log),
            cwd: root,
        };
        CheckIn::begin(Settings::from_process(), &identity).map(|checkin| Self { checkin, sha })
    }

    /// The stage `stage`, `done` suites of `total`.
    pub fn step(&mut self, stage: &str, done: u32, total: u32) {
        self.checkin.step(stage, u64::from(done), u64::from(total));
    }

    /// The run's end with exit code `code`; waits for the queued check-ins.
    pub fn done(&mut self, code: i32) {
        self.checkin.done(code == 0, self.sha.as_deref());
    }
}
