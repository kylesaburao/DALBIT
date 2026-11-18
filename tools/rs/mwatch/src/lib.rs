//! `mwatch`, the main watcher (docs/BUILDER.md "Landing on main"; the user, 2026-11-17, "landing simplified"):
//! `tools/land.sh` checks a branch once and pushes without rerunning anything after its rebase, so this watcher runs
//! the suites each push to main reaches, on main as pushed, and reports a failure to the change's owner to fix forward.
//! The director starts it beside the main auto-pull (`tools/director/places.sh serve`); it runs until stopped.
//!
//! One pass ([`pass::pass`]), every [`INTERVAL_S`] seconds:
//! 1. `git fetch` in the main checkout; the range is the last sha it checked (its state file) to `origin/main`. The
//!    first pass only records `origin/main` and runs nothing; a pass with no new commits runs nothing.
//! 2. Its own detached worktree ([`WATCH_DIR`]'s `tree`, never the main checkout) moves to the range's end.
//! 3. `tools/rs/bin/which_suites --files <the range's files>` in that worktree picks the suites ([`plan`]): none, the
//!    listed ones, or the full suite when which_suites says it is required.
//! 4. They run through `tools/rs/bin/run_suites ... --known-red --log <log>` under `tools/rs/bin/mhold slots build`,
//!    the pool's smallest profile, so the watcher holds at most that many of the machine pool's slots and queues
//!    behind other work.
//! 5. On a failure it finds the owners ([`owners`]): each `land:<sha>` done event in the mcheck journals
//!    (`<main checkout>/status/journal/*.jsonl`, written by land.sh) whose sha is in the range, with its writer and
//!    branch. It then checks in one task under the writer [`WATCH_WRITER`]: `mcheck start watch:<sha> --owner
//!    <owner>` and `mcheck block` naming the failed suites, the owners and the log, which the dashboard shows and the
//!    director relays to the owner.
//! 6. The state file moves to the range's end, pass or fail (a failure is fixed forward, by a new push).
//!
//! Each pass prints one line on stdout (the outcome); `--once` runs one pass and exits 0, or 1 when the pass failed to
//! run (a git, which_suites or mcheck call that failed).

pub mod owners;
pub mod pass;
pub mod plan;

/// The watcher's folder: its worktree (`tree`), state file (`last`) and logs (`logs/`).
pub const WATCH_DIR: &str = "/private/tmp/moonlight-watch";
/// Seconds between passes.
pub const INTERVAL_S: u64 = 60;
/// The mcheck writer its check-ins go under.
pub const WATCH_WRITER: &str = "watch";
/// The task prefix of a watcher's check-in, before the range's end sha.
pub const WATCH_TASK: &str = "watch:";
/// The task prefix of land.sh's landing event, before the pushed sha (tools/land.sh's LAND_TASK).
pub const LAND_TASK: &str = "land:";
/// The branch the watcher follows.
pub const UPSTREAM: &str = "origin/main";
