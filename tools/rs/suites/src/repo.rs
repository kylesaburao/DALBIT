//! The repo on disk: its root, and git's file list and state.
//!
//! The Python finds the repo from its own path (`REPO`, two folders above studio/gates); a binary has no such path, so
//! this tool's repo is the git top folder of the folder it is run in.

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use whichsuites::discover::SUITE_ROOTS;

use crate::error::Error;

/// The git program.
const GIT: &str = "git";
/// The cache's folder at the main checkout's root (docs/ops/rules.md "Computed-result cache", "One place, shared").
pub const SHARED_CACHE_DIR: &str = "cache";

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

/// `git ls-files -- <SUITE_ROOTS>`'s lines (`test_files`' input).
///
/// # Errors
/// When git fails.
pub fn suite_root_files(root: &Path) -> Result<Vec<String>, Error> {
    let mut args = vec!["ls-files", "--"];
    args.extend(SUITE_ROOTS);
    Ok(git(root, &args)?.lines().map(str::to_owned).collect())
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
pub fn dirty_paths(root: &Path, snapshot: &Path, head: &str) -> Result<BTreeSet<String>, Error> {
    // Git compares the same private bytes that generated the key to the pinned tree.
    // Include untracked paths even when a later checkout edit changes the ignore rules.
    let tree = format!("--work-tree={}", snapshot.display());
    let diff = git(
        root,
        &[
            &tree,
            "diff",
            "--no-ext-diff",
            "--no-renames",
            "--name-only",
            "-z",
            head,
            "--",
        ],
    )?;
    let other = git(root, &[&tree, "ls-files", "--others", "-z"])?;
    Ok(diff
        .split_terminator('\0')
        .chain(other.split_terminator('\0'))
        .map(str::to_owned)
        .collect())
}
