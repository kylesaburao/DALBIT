//! Prints each suite's lines in discovery order as soon as it and every suite before it are done, whatever order they
//! finish in (run_suites.py's loop over the futures), and stops printing for good once the run is stopped.

use std::io::{self, Write};
use std::sync::{Mutex, MutexGuard, PoisonError};

use crate::outcome::{Outcome, Verdict};

/// What the printer's mutex guards.
#[derive(Debug)]
pub struct State {
    results: Vec<Option<Verdict>>,
    next: usize,
    stopped: bool,
}

/// The ordered printer of one run's verdicts.
#[derive(Debug)]
pub struct Printer {
    state: Mutex<State>,
}

impl Printer {
    /// A printer of `count` suites' verdicts.
    pub fn new(count: usize) -> Self {
        Self {
            state: Mutex::new(State {
                results: vec![None; count],
                next: 0,
                stopped: false,
            }),
        }
    }

    /// The printer's lock: the stop holds it while it ends the suites and exits, so nothing prints after a stop.
    pub fn lock(&self) -> MutexGuard<'_, State> {
        self.state.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// Records suite `index`'s verdict and prints every verdict now ready in order.
    ///
    /// # Errors
    /// When stdout can't be written.
    pub fn record(&self, index: usize, verdict: Verdict) -> io::Result<()> {
        let mut state = self.lock();
        if state.stopped {
            return Ok(());
        }
        if let Some(slot) = state.results.get_mut(index) {
            *slot = Some(verdict);
        }
        let mut out = io::stdout().lock();
        while let Some(Some(ready)) = state.results.get(state.next) {
            for line in &ready.lines {
                writeln!(out, "{line}")?;
            }
            state.next += 1;
        }
        out.flush()
    }

    /// The verdicts' outcomes in order; a suite with no verdict (none should be left) counts as failed.
    pub fn outcomes(&self) -> Vec<Outcome> {
        self.lock()
            .results
            .iter()
            .map(|r| r.as_ref().map_or(Outcome::Fail, |v| v.outcome))
            .collect()
    }
}

impl State {
    /// Marks the run stopped: nothing prints after this.
    pub fn stop(&mut self) {
        self.stopped = true;
    }
}
