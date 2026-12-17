//! Runs the selected suites in parallel on the machine pool (run_suites.py `run_suites`): up to the pool's size of
//! worker threads take work items in order; each item holds one slot while its suites run one after another, with
//! [`LOCK_HELD_ENV`] set so a suite's own heavy children inherit that slot. Verdicts print in discovery order
//! ([`Printer`]).
//!
//! A work item is one suite, as in the Python, or a batch of light suites on one slot ([`crate::batch`]).

use std::collections::VecDeque;
use std::io::{self, Write};
use std::sync::{Mutex, PoisonError};
use std::thread;
use std::time::Instant;

use common::machine_lock::{LOCK_HELD_ENV, Pool};

use crate::outcome::{Outcome, Verdict, judge};
use crate::patterns::Patterns;
use crate::printer::Printer;
use crate::procs::{Processes, SuiteRun};
use crate::select::Suite;

/// The verdict line of a suite whose slot couldn't be taken.
const SLOT_FAILED: &str = "the machine slot couldn't be taken: ";
/// Starts this tool's own stderr lines.
pub const ERROR_PREFIX: &str = "run_suites: ";

/// What a run hands each suite's process and hooks.
pub struct Run<'a> {
    /// The suites, in discovery order of the selection.
    pub suites: &'a [Suite],
    /// The machine pool.
    pub pool: &'a Pool,
    /// The run's processes.
    pub procs: &'a Processes,
    /// The ordered printer.
    pub printer: &'a Printer,
    /// The patterns.
    pub patterns: &'a Patterns,
    /// Variables added to each suite's environment besides [`LOCK_HELD_ENV`].
    pub env: Vec<(String, String)>,
    /// What happens around each suite: a cache's lookup and store, the timing records.
    pub hooks: &'a (dyn Hooks + Sync),
}

/// What a suite ran as, for the hooks.
#[derive(Debug)]
pub struct Ran<'r> {
    /// The suite's index in the run.
    pub index: usize,
    /// How its process ended.
    pub run: &'r SuiteRun,
    /// Its seconds from start to end.
    pub seconds: f64,
    /// The seconds its work item waited for its slot (the first suite run on the slot carries the wait; 0 for the
    /// rest).
    pub slot_wait: f64,
}

/// Hooks around each suite. The Python's mode uses [`NoHooks`].
pub trait Hooks {
    /// Private checkout for a keyed suite. Unkeyed suites inherit the working directory.
    fn directory(&self, _index: usize) -> Option<&std::path::Path> {
        None
    }
    /// A verdict to use without running suite `index` (a cache hit), or `None` to run it.
    fn before(&self, _index: usize) -> Option<Verdict> {
        None
    }
    /// The verdict to print for a suite that ran (given its judged verdict), after recording what is needed.
    fn after(&self, _ran: &Ran<'_>, verdict: Verdict) -> Verdict {
        verdict
    }
}

/// No hooks: every suite runs and prints its judged verdict.
#[derive(Debug, Default)]
pub struct NoHooks;

impl Hooks for NoHooks {}

impl Run<'_> {
    /// Runs every work item (each a list of suite indexes, in order); returns the outcomes in suite order.
    pub fn run(&self, items: Vec<Vec<usize>>) -> Vec<Outcome> {
        let queue = Mutex::new(VecDeque::from(items));
        let workers = self.pool.size().max(1);
        let mut env = self.env.clone();
        env.push((LOCK_HELD_ENV.to_owned(), std::process::id().to_string()));
        thread::scope(|scope| {
            for _ in 0..workers {
                scope.spawn(|| {
                    loop {
                        let next = queue.lock().unwrap_or_else(PoisonError::into_inner).pop_front();
                        let Some(item) = next else { break };
                        self.run_item(&item, &env);
                    }
                });
            }
        });
        self.printer.outcomes()
    }

    fn record(&self, index: usize, verdict: Verdict) {
        if let Err(error) = self.printer.record(index, verdict) {
            let _ = writeln!(io::stderr(), "{ERROR_PREFIX}stdout failed: {error}");
        }
    }

    /// Runs one work item's suites one after another on one slot; a suite with a verdict already (a hit) takes none.
    fn run_item(&self, item: &[usize], env: &[(String, String)]) {
        let mut to_run = Vec::new();
        for &index in item {
            match self.hooks.before(index) {
                Some(verdict) => self.record(index, verdict),
                None => to_run.push(index),
            }
        }
        if to_run.is_empty() {
            return;
        }
        let asked = Instant::now();
        let guard = match self.pool.slot() {
            Ok(guard) => guard,
            Err(error) => {
                for index in to_run {
                    let verdict = Verdict {
                        outcome: Outcome::Fail,
                        lines: vec![format!("FAIL {} ({SLOT_FAILED}{error})", self.suites[index].name)],
                    };
                    self.record(index, verdict);
                }
                return;
            }
        };
        let mut slot_wait = Some(asked.elapsed().as_secs_f64());
        for index in to_run {
            let started = Instant::now();
            let run = match self.procs.run_in(
                &self.suites[index].cmd,
                env,
                self.hooks.directory(index),
                std::time::Duration::from_secs(crate::consts::SUITE_TIMEOUT_S),
            ) {
                Ok(run) => run,
                Err(error) => SuiteRun {
                    code: None,
                    lines: vec![error.to_string()],
                    status: format!("not started: {error}"),
                    finished: false,
                },
            };
            let ran = Ran {
                index,
                run: &run,
                seconds: started.elapsed().as_secs_f64(),
                slot_wait: slot_wait.take().unwrap_or_default(),
            };
            let verdict = judge(self.patterns, &self.suites[index].name, &run);
            let verdict = self.hooks.after(&ran, verdict);
            self.record(index, verdict);
        }
        drop(guard);
    }
}
