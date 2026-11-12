//! `mtargets`, the cap on the machine's cargo targets (tools/rs/README.md "mtargets"). Every worktree builds Rust with
//! targets of its own (docs/BUILDER.md), so idle worktrees' targets pile up. One run finds every target ([`find`]),
//! totals their disk use ([`measure`]) and, when the total is over the cap, deletes the targets of the oldest idle
//! worktrees first until it is not ([`plan`]): never the caller's own, the main checkout's or `CARGO_TARGET_DIR`, and
//! never one a live build uses ([`busy`]). It prints a line per deletion and a summary ([`format`]) and never fails its
//! caller: `tools/rs/check.sh` and the wrappers `bin/run_suites`, `bin/which_suites` and `bin/mhold` run it before
//! their builds when it is installed.
//!
//! - [`find`]: the targets, from the repo's worktree list and the wrappers' trees folders;
//! - [`measure`]: a target's disk use and newest file, and a worktree's newest tracked file;
//! - [`busy`]: the live processes and whether one uses a target;
//! - [`plan`]: the deletion order and the prune loop, pure;
//! - [`format`]: sizes and the printed lines.

pub mod busy;
pub mod find;
pub mod format;
pub mod measure;
pub mod plan;

use std::fs::{self, File};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

use busy::Proc;
use format::Summary;
use plan::Target;

/// The cap on every target's total disk use: the director's number (b4's brief, 2026-11-11, after 66 worktrees'
/// targets reached 128 GB).
pub const TARGETS_CAP_BYTES: u64 = 30 * format::GB;
/// A target is idle when no file in it, or in its worktree's tracked files, changed for this long.
pub const IDLE_SECS: u64 = 2 * 60 * 60;
/// A run within this long of the last one in the same shared folder does nothing: the scripts call it before every
/// build, and a walk of every target takes seconds.
pub const RECHECK_SECS: u64 = 10 * 60;
/// The file in the shared folder whose modified time is the last run's start.
pub const STAMP_NAME: &str = "mtargets.stamp";
/// Prints nothing unless it deleted a target or the total stays over the cap.
pub const QUIET_FLAG: &str = "--quiet";
/// Names the wrappers' shared folder, whose `*-trees/*/target` folders are the per-checkout targets.
pub const SHARED_FLAG: &str = "--shared";
/// The command line.
pub const USAGE: &str = "usage: mtargets [--quiet] [--shared <folder>]";

/// One run's inputs: where it runs, the folders it reads and the limits it keeps.
pub struct Config {
    /// The caller's working folder; its git checkout is the caller's, and its repo's worktrees are searched.
    pub cwd: PathBuf,
    /// The wrappers' shared folder, when given.
    pub shared: Option<PathBuf>,
    /// `CARGO_TARGET_DIR`, when set: the caller's own target, kept.
    pub own_target: Option<PathBuf>,
    /// The cap on the total, in bytes.
    pub cap: u64,
    /// How long a target and its worktree must be unchanged to count as idle.
    pub idle: Duration,
    /// How soon after the last run a run does nothing (zero checks every time).
    pub recheck: Duration,
    /// The time the run takes as now.
    pub now: SystemTime,
    /// Print nothing unless something was deleted or the total stays over the cap.
    pub quiet: bool,
}

/// The parsed command line: quiet, and the shared folder.
pub fn parse_args(argv: &[String]) -> Result<(bool, Option<PathBuf>), String> {
    let (mut quiet, mut shared) = (false, None);
    let mut rest = argv.iter();
    while let Some(arg) = rest.next() {
        match arg.as_str() {
            QUIET_FLAG => quiet = true,
            SHARED_FLAG => match rest.next() {
                Some(folder) => shared = Some(PathBuf::from(folder)),
                None => return Err(format!("{SHARED_FLAG} needs a folder")),
            },
            other => return Err(format!("unknown argument {other}")),
        }
    }
    Ok((quiet, shared))
}

/// One run: finds and measures every target, and over the cap deletes the oldest idle ones until the total is under
/// it, writing its lines to `out`. `probe` lists the live processes, or `None` when they can't be read, which keeps
/// every target. An error is one the caller prints; the run deletes nothing after it.
pub fn run(config: &Config, probe: &dyn Fn() -> Option<Vec<Proc>>, out: &mut dyn Write) -> io::Result<()> {
    let Some(caller) = find::toplevel(&config.cwd) else {
        if !config.quiet {
            writeln!(out, "{}not in a git checkout; nothing checked", format::PREFIX)?;
        }
        return Ok(());
    };
    if let Some(shared) = &config.shared
        && recently_checked(shared, config)
    {
        if !config.quiet {
            writeln!(
                out,
                "{}checked under {}s ago; skipped",
                format::PREFIX,
                config.recheck.as_secs()
            )?;
        }
        return Ok(());
    }
    let found = find::targets(&caller, config.shared.as_deref(), config.own_target.as_deref())?;
    let usages = measure::par_map(&found, |f| measure::usage(&f.path));
    let mut targets: Vec<Target> = found
        .iter()
        .zip(&usages)
        .map(|(f, u)| Target {
            path: f.path.clone(),
            bytes: u.bytes,
            last_active: None,
            protected: f.protected,
            busy: false,
        })
        .collect();
    let before: u64 = targets.iter().map(|t| t.bytes).sum();
    let mut summary = Summary {
        count: targets.len(),
        before,
        after: before,
        cap: config.cap,
        deleted: 0,
    };
    if before > config.cap {
        let procs = probe();
        if procs.is_none() {
            writeln!(out, "{}ps or lsof couldn't be read; every target kept", format::PREFIX)?;
        }
        let trees = measure::par_map(&found, |f| {
            if f.protected {
                Err(io::Error::other("protected"))
            } else {
                measure::tracked_newest(&f.worktree)
            }
        });
        for (((target, f), usage), tree) in targets.iter_mut().zip(&found).zip(&usages).zip(trees) {
            target.busy = procs.as_ref().is_none_or(|p| busy::uses(p, &f.path, &f.worktree));
            target.last_active = tree.ok().map(|t| latest(usage.newest, t));
        }
        let order = plan::idle_order(&targets, config.now, config.idle);
        let pruned = plan::prune(&targets, &order, before, config.cap, delete_target);
        for (i, result) in &pruned.steps {
            let target = &targets[*i];
            match result {
                Ok(()) => writeln!(out, "{}", format::deleted_line(&target.path, target.bytes))?,
                Err(error) => writeln!(out, "{}", format::failed_line(&target.path, error))?,
            }
        }
        summary.after = pruned.total;
        summary.deleted = pruned.steps.iter().filter(|(_, r)| r.is_ok()).count();
    }
    if !config.quiet || summary.deleted > 0 || summary.after > config.cap {
        writeln!(out, "{}", format::summary_line(&summary))?;
    }
    Ok(())
}

/// The later of two times, either possibly unknown; the epoch when both are.
fn latest(a: Option<SystemTime>, b: Option<SystemTime>) -> SystemTime {
    a.into_iter().chain(b).max().unwrap_or(SystemTime::UNIX_EPOCH)
}

/// Whether the stamp in `shared` is newer than `config.recheck`; when it isn't, the stamp is set to now (a stamp that
/// can't be written leaves every run checking).
fn recently_checked(shared: &Path, config: &Config) -> bool {
    let stamp = shared.join(STAMP_NAME);
    let last = fs::metadata(&stamp).and_then(|m| m.modified()).ok();
    if let Some(last) = last
        && config.now.duration_since(last).is_ok_and(|age| age < config.recheck)
    {
        return true;
    }
    let _ = File::create(&stamp).and_then(|f| f.set_modified(config.now));
    false
}

/// Deletes one target by its exact path, only when it is a real folder (not a link) named `find::TARGET_NAME`.
fn delete_target(path: &Path) -> io::Result<()> {
    let named = path.file_name().is_some_and(|n| n == find::TARGET_NAME);
    let folder = fs::symlink_metadata(path).is_ok_and(|m| m.is_dir());
    if !named || !folder {
        return Err(io::Error::other(format!("not a {} folder", find::TARGET_NAME)));
    }
    fs::remove_dir_all(path)
}
