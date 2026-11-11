//! The repo on disk: its root, git's file list and state, and file reads as Python's text mode gives them.
//!
//! The Python finds the repo from its own path (`REPO`, two folders above studio/gates); a binary has no such path, so
//! this tool's repo is the git top folder of the folder it is run in.

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::consts::STUDIO;
use crate::discover::SuiteFiles;
use crate::error::Error;
use crate::py::text::decode;

/// The git program.
const GIT: &str = "git";
/// The cache's folder at the main checkout's root (docs/ops/rules.md "Computed-result cache", "One place, shared").
pub const SHARED_CACHE_DIR: &str = "cache";
/// `git status --porcelain`'s status field width before a path.
const PORCELAIN_PATH_AT: usize = 3;
/// A rename's arrow in `git status --porcelain`.
const RENAME_ARROW: &str = " -> ";

/// Runs git in `dir` and returns its stdout as text.
///
/// # Errors
/// When git can't be run or exits non-zero.
pub fn git(dir: &Path, args: &[&str]) -> Result<String, Error> {
    let shown = format!("{GIT} {}", args.join(" "));
    let out = Command::new(GIT)
        .args(args)
        .current_dir(dir)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| Error::Git(shown.clone(), e.to_string()))?;
    if !out.status.success() {
        return Err(Error::Git(
            shown,
            String::from_utf8_lossy(&out.stderr).trim().to_owned(),
        ));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

/// The git top folder of `dir`: the repo the run works in.
///
/// # Errors
/// When `dir` is not in a git repo.
pub fn root_of(dir: &Path) -> Result<PathBuf, Error> {
    Ok(PathBuf::from(git(dir, &["rev-parse", "--show-toplevel"])?.trim_end()))
}

/// The main checkout's root, where the one shared `cache/` lives: the parent of git's common dir (docs/ops/rules.md
/// "Computed-result cache", "One place, shared"), the same from every worktree.
///
/// # Errors
/// When git can't say.
pub fn shared_root(dir: &Path) -> Result<PathBuf, Error> {
    let common = git(dir, &["rev-parse", "--path-format=absolute", "--git-common-dir"])?;
    let common = PathBuf::from(common.trim_end());
    common.parent().map(Path::to_path_buf).ok_or_else(|| {
        Error::Git(
            "git rev-parse --git-common-dir".to_owned(),
            "no parent folder".to_owned(),
        )
    })
}

/// `git ls-files -- studio`'s lines (`test_files`' input).
///
/// # Errors
/// When git fails.
pub fn studio_files(root: &Path) -> Result<Vec<String>, Error> {
    Ok(git(root, &["ls-files", "--", STUDIO])?
        .lines()
        .map(str::to_owned)
        .collect())
}

/// The commit checked out.
///
/// # Errors
/// When git fails.
pub fn head(root: &Path) -> Result<String, Error> {
    Ok(git(root, &["rev-parse", "HEAD"])?.trim_end().to_owned())
}

/// The paths that differ from the commit checked out: changed, staged, deleted or untracked (not ignored).
///
/// # Errors
/// When git fails.
pub fn dirty_paths(root: &Path) -> Result<BTreeSet<String>, Error> {
    let text = git(
        root,
        &["status", "--porcelain", "--untracked-files=all", "--no-renames"],
    )?;
    Ok(text
        .lines()
        .filter_map(|line| line.get(PORCELAIN_PATH_AT..))
        .map(|path| path.rsplit(RENAME_ARROW).next().unwrap_or(path).to_owned())
        .collect())
}

/// Reads files under the repo root as Python's text mode does (UTF-8 with replacement, universal newlines).
#[derive(Debug)]
pub struct Disk {
    root: PathBuf,
}

impl Disk {
    /// Reads under `root`.
    pub fn new(root: &Path) -> Self {
        Self {
            root: root.to_path_buf(),
        }
    }
}

impl SuiteFiles for Disk {
    fn read(&self, path: &str) -> Result<String, Error> {
        std::fs::read(self.root.join(path))
            .map(|bytes| decode(&bytes))
            .map_err(|e| Error::Read(path.to_owned(), e.to_string()))
    }

    fn exists(&self, path: &str) -> bool {
        self.root.join(path).exists()
    }
}
