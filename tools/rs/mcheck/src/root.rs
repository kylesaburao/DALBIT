//! The shared root: the main checkout, the parent of `git rev-parse --git-common-dir` from the caller's folder, so
//! every worktree's calls land in one journal folder. [`ROOT_ENV`] overrides it. A start also records the caller's
//! branch. Without the override a call runs one git command (two for a start); with it, none (one for a start).

use std::ffi::OsString;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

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

/// The root for a call from `cwd`: `env_root` when set, else the parent of the common git dir.
pub fn locate(cwd: &Path, env_root: Option<OsString>) -> Result<PathBuf, McheckError> {
    if let Some(root) = env_root.filter(|root| !root.is_empty()) {
        return Ok(PathBuf::from(root));
    }
    let common = git_line(cwd, &COMMON_DIR_ARGS)
        .map_err(|error| McheckError::Root(format!("{GIT} couldn't run: {error}")))?
        .ok_or_else(|| {
            McheckError::Root(format!(
                "{} is not in a git repository and {ROOT_ENV} is not set",
                cwd.display()
            ))
        })?;
    let common = PathBuf::from(common);
    common
        .parent()
        .map(Path::to_path_buf)
        .ok_or_else(|| McheckError::Root(format!("the common git dir {} has no parent", common.display())))
}

/// The caller's current branch, when `cwd` is in a repository with a branch checked out.
pub fn branch(cwd: &Path) -> Option<String> {
    git_line(cwd, &BRANCH_ARGS).ok().flatten()
}
