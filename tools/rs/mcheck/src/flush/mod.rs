//! `mcheck flush` (brief 63 items 7 and 8): copies journal lines not yet flushed into the progress worktree beside
//! the main checkout (`<root's parent>/<root's name>-progress`, branch `progress`), commits them and pushes. One flush
//! at a time, under the flush lock beside the machine pool's lock files; every flush writes the stamp beside it.
//! Nothing new means no commit. `--if-due` flushes only when the lock is free and the last flush is
//! [`due::FLUSH_INTERVAL`] old or more, and otherwise exits 0 silently.
//!
//! - [`copy`]: the journal lines to copy and where they go;
//! - [`tree`]: the worktree, the commit and the push;
//! - [`due`]: the stamp, when a flush is due, and the detached self-flush;
//! - [`git`]: git commands with a timeout and no prompt.

pub mod copy;
pub mod due;
pub mod git;
pub mod tree;

use std::ffi::OsString;
use std::fmt;
use std::fs::{File, OpenOptions, TryLockError};
use std::io;
use std::path::{Path, PathBuf};

use common::machine_lock::FULL_RUN_LOCK;

use crate::root::GIT;

/// The environment variable that overrides the flush lock's path (tests use a temp file); the stamp sits beside it.
pub const FLUSH_LOCK_ENV: &str = "MCHECK_FLUSH_LOCK";
/// The flush lock's suffix after the machine pool's queue file (`FULL_RUN_LOCK`), so it sits beside the pool's
/// lock files.
pub const FLUSH_LOCK_SUFFIX: &str = ".mcheck-flush";
/// The stamp's suffix after the flush lock's path.
pub const STAMP_SUFFIX: &str = ".last";
/// The progress worktree's suffix after the main checkout's folder name.
pub const TREE_SUFFIX: &str = "-progress";
/// Starts every line a flush prints.
pub const OUTPUT_PREFIX: &str = "mcheck flush: ";
/// The args that print the common git dir as an absolute path.
const COMMON_DIR_ARGS: [&str; 3] = ["rev-parse", "--path-format=absolute", "--git-common-dir"];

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
}

impl FlushPaths {
    /// The paths of a flush of `root`, with the lock at `lock_override` (the [`FLUSH_LOCK_ENV`] value) when set.
    pub fn new(root: &Path, lock_override: Option<OsString>) -> Result<Self, FlushError> {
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
        let mut stamp = lock.as_os_str().to_owned();
        stamp.push(STAMP_SUFFIX);
        Ok(Self {
            root: root.to_path_buf(),
            tree,
            lock,
            stamp: PathBuf::from(stamp),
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
    /// `--if-due` found the lock held or the last flush too recent, and did nothing.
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

/// Checks `root` is the main checkout of a repository (the parent of its own common git dir), so a flush never
/// works on a repository that merely contains it.
fn check_root(root: &Path) -> Result<(), FlushError> {
    let common = git::ok(root, &COMMON_DIR_ARGS)?;
    let found = Path::new(&common).parent().map(Path::to_path_buf);
    let same = match (found.map(|path| path.canonicalize()), root.canonicalize()) {
        (Some(Ok(found)), Ok(root)) => found == root,
        _ => false,
    };
    if same {
        Ok(())
    } else {
        Err(FlushError::Setup(format!(
            "{} is not a main checkout (its common git dir is {common})",
            root.display()
        )))
    }
}

/// Opens (creating) the flush lock at `path`.
fn open_lock(path: &Path) -> Result<File, FlushError> {
    OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(path)
        .map_err(|source| FlushError::io(format!("open the flush lock {}", path.display()), source))
}

/// Takes the flush lock: blocking, or with `if_due` only when it is free (none when it is held).
fn take_lock(file: &File, if_due: bool) -> Result<bool, FlushError> {
    let what = || "take the flush lock".to_owned();
    if if_due {
        return match file.try_lock() {
            Ok(()) => Ok(true),
            Err(TryLockError::WouldBlock) => Ok(false),
            Err(TryLockError::Error(source)) => Err(FlushError::io(what(), source)),
        };
    }
    loop {
        match file.lock() {
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(source) => return Err(FlushError::io(what(), source)),
            Ok(()) => return Ok(true),
        }
    }
}

/// Flushes at `now_ms` (unix milliseconds): with `if_due`, only when the lock is free and the stamp is old enough.
pub fn flush(paths: &FlushPaths, if_due: bool, now_ms: u64) -> Result<Flushed, FlushError> {
    let lock = open_lock(&paths.lock)?;
    if !take_lock(&lock, if_due)? {
        return Ok(Flushed::Skipped);
    }
    if if_due && !due::is_due(due::read_stamp(&paths.stamp), now_ms) {
        return Ok(Flushed::Skipped);
    }
    due::write_stamp(&paths.stamp, now_ms)
        .map_err(|source| FlushError::io(format!("write the stamp {}", paths.stamp.display()), source))?;
    check_root(&paths.root)?;
    tree::ensure(&paths.root, &paths.tree)?;
    let copied = copy::copy(&paths.root, &paths.tree)
        .map_err(|source| FlushError::io(format!("copy into {}", paths.tree.display()), source))?;
    let commit = tree::commit(&paths.tree)?;
    let pushed = tree::push(&paths.tree)?;
    Ok(Flushed::Ran {
        copied: copied.events,
        commit,
        pushed,
    })
}
