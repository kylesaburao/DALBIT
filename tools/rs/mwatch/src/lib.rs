//! `mwatch`, the main watcher (docs/BUILDER.md "Landing on main"; the user, 2026-11-17, "landing simplified": "A
//! watcher reruns the affected suites on main after each push; a failure goes straight to the change's owner to fix
//! forward"). `tools/land.sh` checks a branch once and pushes with no rerun after its rebase, so this watcher runs the
//! suites each push to main reaches, on main as pushed, and posts a failure for its owner.
//! The director starts it beside the main auto-pull (`tools/director/places.sh serve`); it runs until stopped.
//!
//! One pass ([`pass::pass`]), every [`INTERVAL_S`] seconds:
//! 1. `git fetch -q origin main` in the main checkout, then the range ([`range::pick`]): from the last sha checked
//!    ([`state`], in the git common dir) to `origin/main`. The first pass, and a pass whose last sha is gone or shares no
//!    history with main, only record the tip. No new commit is idle. A main that moved to a different line is checked
//!    from the merge-base of the last sha and the tip, so only the new tip's commits count; a main moved back to an
//!    ancestor of the last sha has nothing new.
//! 2. The watcher's own detached worktree ([`WATCH_DIR`]'s `tree`, never a served or the main checkout) is reset to the
//!    tip and cleaned ([`tree`]).
//! 3. `tools/rs/bin/which_suites <base>` in that worktree ([`plan`]) gives none, the listed suites or the full suite.
//!    The full suite is never run: the watcher posts that it would be needed and moves on.
//! 4. The listed suites run as `tools/rs/bin/run_suites --only <name>... --known-red` under `tools/rs/bin/mhold
//!    slots check` ([`CHECK_PROFILE`], 8 machine-pool slots, queued behind other work), its output in a log file
//!    ([`run`]); a failure already red on main is a KNOWN RED line and passes.
//! 5. The state moves to the tip, pass or fail (a failure is fixed forward by a new push). A failure, or the full suite
//!    being needed, is posted through `mcheck` ([`post`]) as a `watch:<tip>` task under the writer [`WATCH_WRITER`]:
//!    `mcheck start` owned by the tip commit's author ([`owner`]) and `mcheck block` with the failed suite lines, the
//!    log and each pushed commit's sha, author and subject, which the dashboard shows and the director routes to the
//!    owner. A pass that passes posts nothing.
//!
//! A pass that can't run (git, which_suites or mcheck fails) prints `ERROR <why>` and keeps the state, so the next
//! pass tries the same range again. Each pass but an idle one prints one line (its outcome); `--once` runs one pass
//! and exits 0, or 1 when the pass couldn't run. Stopping the watcher doesn't stop a suite run it started.
//!
//! Modules: [`error`] the typed error, [`exec`] and [`git`] the processes, [`state`] the last sha, [`range`] the pure
//! range choice, [`tree`] the worktree, [`plan`] which_suites' answer, [`run`] the suites, [`owner`] the owner name,
//! [`post`] the check-in, [`pass`] one pass and its [`pass::Config`].

pub mod error;
pub mod exec;
pub mod git;
pub mod owner;
pub mod pass;
pub mod plan;
pub mod post;
pub mod range;
pub mod run;
pub mod state;
pub mod tree;

/// The watcher's folder: its worktree ([`TREE`]) and logs ([`LOGS`]).
pub const WATCH_DIR: &str = "/private/tmp/moonlight-watch";
/// The worktree's folder in [`WATCH_DIR`].
pub const TREE: &str = "tree";
/// The suites' logs' folder in [`WATCH_DIR`].
pub const LOGS: &str = "logs";
/// The state file's name, in the git common dir.
pub const STATE_FILE: &str = "mwatch-last";
/// Seconds between passes.
pub const INTERVAL_S: u64 = 60;
/// The mcheck writer its check-ins go under.
pub const WATCH_WRITER: &str = "watch";
/// The task prefix of a check-in, before the tip's short sha.
pub const WATCH_TASK: &str = "watch:";
/// The branch the watcher follows, as `git fetch` names it and as the remote-tracking ref.
pub const REMOTE: &str = "origin";
/// The branch's name on the remote.
pub const BRANCH: &str = "main";
/// The remote-tracking ref of [`BRANCH`].
pub const UPSTREAM: &str = "origin/main";
/// The pool profile the suites run under (`tools/rs/bin/mhold slots`): `check`'s 8 slots.
pub const CHECK_PROFILE: &str = "check";
/// The tools, relative to the worktree.
pub const WHICH_TOOL: &str = "tools/rs/bin/which_suites";
/// run_suites, relative to the worktree.
pub const RUN_TOOL: &str = "tools/rs/bin/run_suites";
/// mhold, relative to the worktree.
pub const HOLD_TOOL: &str = "tools/rs/bin/mhold";
/// The check-in tool, on PATH.
pub const MCHECK_TOOL: &str = "mcheck";
/// The digits of a sha that name a range's end in a task, a log and a line.
pub const SHORT_SHA: usize = 12;

/// A sha as the first [`SHORT_SHA`] characters.
pub fn short(sha: &str) -> &str {
    sha.get(..SHORT_SHA).unwrap_or(sha)
}
