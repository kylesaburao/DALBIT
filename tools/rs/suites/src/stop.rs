//! The run's stop (run_suites.py `trap_stop`, docs/BUILDER.md "Heavy runs" item 4): on SIGTERM or SIGINT the run
//! starts no more suites, ends every running suite's group, prints the STOPPED line in place of the DONE line and
//! exits with [`SIGNAL_EXIT_BASE`] plus the signal's number. Its machine-pool slots and the full-suite lock are
//! flocks, so they free with the process.
//!
//! signal-hook's safe API only sets a flag (a handler can do nothing else safely), and a thread blocked in a flock
//! never sees it, so a watcher thread of its own looks at the flag every [`STOP_POLL`] and does the stop. It holds the
//! printer's lock from the moment it starts, so no suite's line prints after a stop has begun.

use std::io::{self, Write};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;

use signal_hook::consts::{SIGINT, SIGTERM};
use signal_hook::flag;

use crate::consts::{SIGNAL_EXIT_BASE, STOP_GRACE, STOP_POLL, STOPPED_LINE};
use crate::printer::Printer;
use crate::procs::Processes;
use crate::template::fill;

/// The signals that stop the run (`STOP_SIGNALS`, studio/gates/run_suites.py:77), with the names the STOPPED line gives
/// them (Python's `signal.Signals(n).name`).
pub const STOP_SIGNALS: [(i32, &str); 2] = [(SIGTERM, "SIGTERM"), (SIGINT, "SIGINT")];
/// The flag's value while no signal has come.
const NO_SIGNAL: usize = 0;

/// Makes [`STOP_SIGNALS`] stop the run from now on: a watcher thread ends `procs`' groups, prints the STOPPED line,
/// calls `on_stop` with the exit code (the status file's `done`) and exits.
///
/// # Errors
/// When signal-hook can't register a handler.
pub fn trap(procs: Arc<Processes>, printer: Arc<Printer>, on_stop: Box<dyn Fn(i32) + Send>) -> io::Result<()> {
    let received = Arc::new(AtomicUsize::new(NO_SIGNAL));
    for (signal, _) in STOP_SIGNALS {
        let value = usize::try_from(signal).map_err(io::Error::other)?;
        flag::register_usize(signal, Arc::clone(&received), value)?;
    }
    thread::spawn(move || {
        loop {
            thread::sleep(STOP_POLL);
            let value = received.load(Ordering::SeqCst);
            if value == NO_SIGNAL {
                continue;
            }
            let signal = i32::try_from(value).unwrap_or(SIGTERM);
            let mut gate = printer.lock();
            gate.stop();
            let count = procs.stop(STOP_GRACE);
            let name = STOP_SIGNALS.iter().find(|(s, _)| *s == signal).map_or("", |(_, n)| *n);
            let line = fill(STOPPED_LINE, &[("name", name), ("count", &count.to_string())]);
            let mut out = io::stdout().lock();
            let _ = writeln!(out, "{line}");
            let _ = out.flush();
            on_stop(SIGNAL_EXIT_BASE + signal);
            std::process::exit(SIGNAL_EXIT_BASE + signal);
        }
    });
    Ok(())
}
