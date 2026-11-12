//! The shared root: the main checkout, the parent of the common git dir (`git rev-parse --git-common-dir`) from the
//! caller's folder, so every worktree's calls land in one journal folder. [`ROOT_ENV`] overrides it. A start also
//! records the caller's branch. Both are read from the repository's files ([`crate::discover`]), with no git process;
//! git answers instead only when the walk can't: a layout it doesn't read, no `.git` found (git also knows bare repos
//! and being inside a git dir), or one of git's location variables set.

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::discover::{self, Found};
use crate::error::McheckError;

/// The environment variable that overrides the root (tests use a temp folder).
pub const ROOT_ENV: &str = "MCHECK_ROOT";
/// The git program.
pub const GIT: &str = "git";
/// Prints the common git dir as an absolute path.
const COMMON_DIR_ARGS: [&str; 3] = ["rev-parse", "--path-format=absolute", "--git-common-dir"];
/// Prints the current branch's short name, or fails quietly when HEAD is detached.
const BRANCH_ARGS: [&str; 4] = ["symbolic-ref", "--quiet", "--short", "HEAD"];

/// Runs git in `cwd` and returns its trimmed stdout when it succeeded with some output.
fn git_line(cwd: &Path, args: &[&str]) -> Result<Option<String>, std::io::Error> {
    let output = Command::new(GIT)
        .args(args)
        .current_dir(cwd)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()?;
    let text = String::from_utf8_lossy(&output.stdout).trim().to_owned();
    Ok((output.status.success() && !text.is_empty()).then_some(text))
}

/// What the file walk finds from `cwd`, or [`Found::Unexpected`] when one of git's location variables is set.
fn walk(cwd: &Path) -> Found {
    if let Some(name) = discover::LOCATION_ENV
        .iter()
        .find(|name| std::env::var_os(name).is_some())
    {
        return Found::Unexpected(format!("{name} is set"));
    }
    discover::discover(cwd, &discover::ceilings(std::env::var_os(discover::CEILING_ENV)))
}

/// The root for a call from `cwd`: `env_root` when set, else the parent of the common git dir.
pub fn locate(cwd: &Path, env_root: Option<OsString>) -> Result<PathBuf, McheckError> {
    if let Some(root) = env_root.filter(|root| !root.is_empty()) {
        return Ok(PathBuf::from(root));
    }
    let common = match walk(cwd) {
        Found::Repo { common_dir, .. } => common_dir,
        Found::Nothing | Found::Unexpected(_) => common_dir_from_git(cwd)?,
    };
    common
        .parent()
        .map(Path::to_path_buf)
        .ok_or_else(|| McheckError::Root(format!("the common git dir {} has no parent", common.display())))
}

/// The common git dir as git gives it (the fallback of [`locate`]).
fn common_dir_from_git(cwd: &Path) -> Result<PathBuf, McheckError> {
    let common = git_line(cwd, &COMMON_DIR_ARGS)
        .map_err(|error| McheckError::Root(format!("{GIT} couldn't run: {error}")))?
        .ok_or_else(|| {
            McheckError::Root(format!(
                "{} is not in a git repository and {ROOT_ENV} is not set",
                cwd.display()
            ))
        })?;
    Ok(PathBuf::from(common))
}

/// The caller's current branch, when `cwd` is in a repository with a branch checked out: read from `HEAD`, or asked
/// of git when the walk or `HEAD` isn't one it reads.
pub fn branch(cwd: &Path) -> Option<String> {
    if let Found::Repo { git_dir, .. } = walk(cwd)
        && let Ok(branch) = discover::head_branch(&git_dir)
    {
        return branch;
    }
    git_line(cwd, &BRANCH_ARGS).ok().flatten()
}
