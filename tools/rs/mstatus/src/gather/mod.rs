//! The thin gatherers: each reads one source (git, the jobs root, the pool's lock files, places.sh) into the
//! [`crate::model`] data, and reports a failure as its block's reason rather than ending the screen.

pub mod branches;
pub mod git;
pub mod jobs;
pub mod places;
pub mod pool;

use std::path::PathBuf;

use crate::model::{Places, Snapshot};

/// Where the gatherers look.
#[derive(Clone, Debug)]
pub struct Sources {
    /// A folder in the repo.
    pub cwd: PathBuf,
    /// The ref the branches are compared with.
    pub upstream: String,
    /// The jobs root.
    pub jobs_root: PathBuf,
    /// The machine pool's queue file.
    pub pool_path: PathBuf,
    /// The pool's size, or `None` for the machine's.
    pub pool_size: Option<usize>,
    /// The full-suite lock.
    pub full_suite_path: PathBuf,
    /// The places script, from the main checkout's root.
    pub places_script: String,
}

/// Gathers one screen at `now` with a window of `hours`.
pub fn gather(sources: &Sources, now: u64, hours: u64) -> Snapshot {
    let worktrees = git::worktrees(&sources.cwd);
    let branches = worktrees
        .as_ref()
        .map_err(Clone::clone)
        .and_then(|found| branches::gather(&sources.cwd, &sources.upstream, found, now, hours));
    let places = match worktrees.as_ref().map(|found| found.first()) {
        Ok(Some(main)) => places::gather(std::path::Path::new(&main.path), &sources.places_script),
        Ok(None) => failed_places("git worktree list named no main checkout".to_owned()),
        Err(reason) => failed_places(reason.clone()),
    };
    Snapshot {
        hours,
        now,
        branches,
        jobs_root: sources.jobs_root.display().to_string(),
        jobs: jobs::gather(&sources.jobs_root, now, hours, jobs::pid_alive),
        pool: pool::gather(&sources.pool_path, sources.pool_size, &sources.full_suite_path),
        places,
    }
}

fn failed_places(reason: String) -> Places {
    Places {
        lines: Vec::new(),
        failure: Some(reason),
    }
}
