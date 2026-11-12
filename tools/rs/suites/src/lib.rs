//! `run_suites`: runs every offline suite in the checkout by the command its own header gives; run it through its
//! wrapper, `tools/rs/bin/run_suites`. It replaced studio/gates/run_suites.py, rewritten whole at byte parity (the same
//! arguments gave the same stdout, stderr and exit code); `tools/rs/README.md` "suites" is its spec and says what it
//! adds.
//!
//! - [`app`]: a whole run, from the command line to the exit code;
//! - [`cli`]: argparse's parse of the command line;
//! - [`select`]: the suites a run selects; discovery is the whichsuites crate's, the one owner of discovery and of
//!   the walk;
//! - the hold file and its refusal line: the whichsuites crate's `hold`;
//! - [`closure`]: each suite's closure, walked in-process by the whichsuites crate (the hold's reach, the cache key);
//! - [`runner`], [`procs`], [`printer`] and [`stop`]: the parallel run on the machine pool, each suite in a process
//!   group of its own, the ordered lines, and the stop on SIGTERM and SIGINT;
//! - [`outcome`]: a suite's verdict and the DONE line;
//! - [`batch`], [`key`], [`scan`], [`record`], [`hooks`], [`prepare`] and [`timing`]: beyond the Python, the light
//!   suites batched on one slot, the per-suite result cache in the main checkout's `cache/` (on unless
//!   `--no-cache`), the known reds judged against main (`--known-red`), and the per-suite times beside `--log`;
//! - [`summary`]: beyond the Python, the run's first line (the suites and their last measured seconds), and
//!   `--plan`, which prints it alone;
//! - [`checkin`]: with `--log`, the run's check-ins to the status dashboard (brief 63);
//! - [`selftest`]: the lock self-test;
//! - [`repo`]: git and the files on disk;
//! - [`consts`] and [`patterns`]: the Python's named constants and the runner's pattern (the CPython text and `re`
//!   behaviour the output depends on is the whichsuites crate's `py`).

pub mod app;
pub mod batch;
pub mod checkin;
pub mod cli;
pub mod closure;
pub mod consts;
pub mod error;
pub mod hooks;
pub mod key;
pub mod outcome;
pub mod parity;
pub mod patterns;
pub mod prepare;
pub mod printer;
pub mod procs;
pub mod record;
pub mod repo;
pub mod runner;
pub mod scan;
pub mod select;
pub mod selftest;
pub mod stop;
pub mod summary;
mod template;
pub mod timing;

/// Counts [`fresh_temp`]'s folders in this process.
#[cfg(test)]
static TEMPS: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

/// A fresh empty folder per call for the unit tests, named by `name`, the pid and the call's count. A folder a failed
/// run left under a recycled pid is cleared first.
#[cfg(test)]
pub(crate) fn fresh_temp(name: &str) -> std::path::PathBuf {
    let n = TEMPS.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!("suites-{name}-{}-{n}", std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir(&dir).unwrap();
    dir
}
