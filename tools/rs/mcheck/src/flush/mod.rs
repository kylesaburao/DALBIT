//! `mcheck flush` (brief 63 items 7 and 8): copies journal lines not yet flushed into the progress worktree beside
//! the main checkout (`<root's parent>/<root's name>-progress`, branch `progress`), commits them and pushes. One flush
//! at a time, under the flush lock beside the machine pool's lock files; every flush writes the stamp beside it.
//! Nothing new means no commit. `--if-due` flushes only when the lock is free and the last flush is the flush
//! interval ([`due::FLUSH_INTERVAL`]) old or more, and otherwise exits 0 silently. `--when-due` is the self-flush a
//! call starts when the server is down: it flushes at once when due, and otherwise waits, as the only waiter, for the
//! interval's end, then checks for uncopied events under the flush lock.
//!
//! - [`copy`]: the journal lines to copy and where they go;
//! - [`tree`]: the worktree, the commit and the push;
//! - [`run`]: one flush under the lock;
//! - [`when`]: `--when-due`'s wait;
//! - [`due`]: the stamp, the interval, when a flush is due, and the detached self-flush;
//! - [`lock`]: the flush lock and the pending lock;
//! - [`git`]: git commands with a timeout and no prompt.

pub mod copy;
pub mod due;
pub mod git;
pub mod lock;
pub mod run;
mod snapshot;
pub mod tree;
pub mod when;

use std::ffi::OsString;
use std::fmt;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::io;
use std::path::{Path, PathBuf};

use common::machine_lock::FULL_RUN_LOCK;

use crate::root::GIT;

/// How a flush runs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    /// At once, waiting for the lock (`mcheck flush`).
    Now,
    /// Only when the lock is free and a flush is due (`--if-due`).
    IfDue,
    /// At once when due, else after waiting for the interval's end as the only waiter (`--when-due`).
    WhenDue,
}

/// The environment variable that overrides the flush lock's path (tests use a temp file); the stamp sits beside it.
pub const FLUSH_LOCK_ENV: &str = "MCHECK_FLUSH_LOCK";
/// The flush lock's suffix after the machine pool's queue file (`FULL_RUN_LOCK`), so it sits beside the pool's
/// lock files.
pub const FLUSH_LOCK_SUFFIX: &str = ".mcheck-flush";
/// The stamp's suffix after the flush lock's path.
pub const STAMP_SUFFIX: &str = ".last";
/// The pending lock's suffix after the flush lock's path: held by the one `--when-due` waiter.
pub const PENDING_SUFFIX: &str = ".pending";
/// The progress worktree's suffix after the main checkout's folder name.
pub const TREE_SUFFIX: &str = "-progress";
/// Starts every line a flush prints.
pub const OUTPUT_PREFIX: &str = "mcheck flush: ";

/// Why a flush failed.
#[derive(Debug)]
pub enum FlushError {
    /// A file couldn't be read or written.
    Io {
        /// What was being done.
        what: String,
        /// The failure.
        source: io::Error,
    },
    /// A git command failed or ran past its timeout.
    Git {
        /// The command's arguments.
        command: String,
        /// Its stderr, or why it was stopped.
        detail: String,
    },
    /// The root or the progress worktree isn't what a flush needs.
    Setup(String),
}

impl FlushError {
    /// An I/O failure while doing `what`.
    pub fn io(what: impl Into<String>, source: io::Error) -> Self {
        Self::Io {
            what: what.into(),
            source,
        }
    }
}

impl fmt::Display for FlushError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { what, source } => write!(f, "{what}: {source}"),
            Self::Git { command, detail } => write!(f, "{GIT} {command}: {detail}"),
            Self::Setup(reason) => write!(f, "{reason}"),
        }
    }
}

impl std::error::Error for FlushError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } => Some(source),
            Self::Git { .. } | Self::Setup(_) => None,
        }
    }
}

/// Where a flush works.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FlushPaths {
    /// The main checkout (the journals' root).
    pub root: PathBuf,
    /// The progress worktree.
    pub tree: PathBuf,
    /// The flush lock.
    pub lock: PathBuf,
    /// The last flush's stamp.
    pub stamp: PathBuf,
    /// The pending lock of the one waiting self-flush.
    pub pending: PathBuf,
}

impl FlushPaths {
    /// The paths of a flush of `root`, with the lock at `lock_override` (the [`FLUSH_LOCK_ENV`] value) when set.
    pub fn new(root: &Path, lock_override: Option<OsString>) -> Result<Self, FlushError> {
        let root = root
            .canonicalize()
            .map_err(|source| FlushError::io("resolve main checkout", source))?;
        let name = root
            .file_name()
            .ok_or_else(|| FlushError::Setup(format!("the root {} has no folder name", root.display())))?;
        let mut tree_name = name.to_owned();
        tree_name.push(TREE_SUFFIX);
        let tree = root.with_file_name(tree_name);
        let lock = match lock_override.filter(|path| !path.is_empty()) {
            Some(path) => PathBuf::from(path),
            None => PathBuf::from(format!("{FULL_RUN_LOCK}{FLUSH_LOCK_SUFFIX}")),
        };
        // Each clone has its own deadline and pending waiter. The exclusion lock remains machine-wide.
        let mut key = DefaultHasher::new();
        root.hash(&mut key);
        let beside = |suffix: &str| {
            let mut path = lock.as_os_str().to_owned();
            path.push(format!(".{:016x}{suffix}", key.finish()));
            PathBuf::from(path)
        };
        Ok(Self {
            root,
            tree,
            stamp: beside(STAMP_SUFFIX),
            pending: beside(PENDING_SUFFIX),
            lock,
        })
    }

    /// The paths for `root` with the process's [`FLUSH_LOCK_ENV`].
    pub fn from_env(root: &Path) -> Result<Self, FlushError> {
        Self::new(root, std::env::var_os(FLUSH_LOCK_ENV))
    }
}

/// What a flush did.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Flushed {
    /// `--if-due` found the lock held or the last flush too recent, or `--when-due` found a waiter already or a flush
    /// that covered its wait, and did nothing.
    Skipped,
    /// It ran.
    Ran {
        /// Lines copied by this flush.
        copied: usize,
        /// Its commit, when anything changed.
        commit: Option<tree::Commit>,
        /// Commits pushed.
        pushed: u64,
    },
}

impl Flushed {
    /// The one line a flush prints; none for a skip.
    pub fn line(&self) -> Option<String> {
        let Self::Ran { copied, commit, pushed } = self else {
            return None;
        };
        let committed = match commit {
            Some(commit) => format!(
                "copied {copied} events; committed {} \"{}\"",
                commit.sha, commit.message
            ),
            None => "nothing new".to_owned(),
        };
        let pushed = match pushed {
            0 => "nothing to push".to_owned(),
            n => format!("pushed {n} commits to {}/{}", tree::REMOTE, tree::BRANCH),
        };
        Some(format!("{OUTPUT_PREFIX}{committed}; {pushed}"))
    }
}

/// Flushes at `now_ms` (unix milliseconds) in `mode`.
pub fn flush(paths: &FlushPaths, mode: Mode, now_ms: u64) -> Result<Flushed, FlushError> {
    match mode {
        Mode::Now => {
            let lock = lock::open(&paths.lock)?;
            lock::take(&lock)?;
            run::run(paths, now_ms)
        }
        Mode::IfDue => {
            let lock = lock::open(&paths.lock)?;
            if !lock::try_take(&lock)? || !due::is_due(due::read_stamp(&paths.stamp), now_ms, due::interval()) {
                return Ok(Flushed::Skipped);
            }
            run::run(paths, now_ms)
        }
        Mode::WhenDue => when::when_due(paths, now_ms, due::interval(), &when::SystemClock),
    }
}
