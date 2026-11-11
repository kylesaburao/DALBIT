//! The git calls a job makes, each `git -C <dir> ...` so nothing depends on the process's working folder. Each
//! returns git's trimmed stdout, or an error naming the command and git's first stderr line.

use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

/// The git program.
const GIT: &str = "git";
/// Peels a ref to its commit in `rev-parse --verify`.
const COMMIT_PEEL: &str = "^{commit}";

/// Runs `git -C <dir> <args>` and returns its trimmed stdout.
fn git(dir: &Path, args: &[&str]) -> Result<String, String> {
    let output = Command::new(GIT)
        .arg("-C")
        .arg(dir)
        .args(args)
        .stdin(Stdio::null())
        .output()
        .map_err(|error| format!("{GIT} {}: {error}", args.join(" ")))?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        let reason = stderr.lines().next().unwrap_or_default();
        return Err(format!(
            "{GIT} {} ended with {}: {reason}",
            args.join(" "),
            output.status
        ));
    }
    Ok(String::from_utf8_lossy(&output.stdout).trim().to_owned())
}

/// The top folder of the repo holding `dir`.
pub fn toplevel(dir: &Path) -> Result<PathBuf, String> {
    git(dir, &["rev-parse", "--show-toplevel"]).map(PathBuf::from)
}

/// The full sha of the commit `reference` names in the repo at `repo`.
pub fn resolve(repo: &Path, reference: &str) -> Result<String, String> {
    let spec = format!("{reference}{COMMIT_PEEL}");
    git(repo, &["rev-parse", "--verify", "--quiet", "--end-of-options", &spec])
        .map_err(|_| format!("ref {reference:?} names no commit"))
}

/// Adds a detached worktree at `path` on `sha`.
pub fn worktree_add(repo: &Path, path: &Path, sha: &str) -> Result<(), String> {
    let path = path.to_string_lossy();
    git(repo, &["worktree", "add", "--detach", &path, sha]).map(drop)
}

/// Removes the worktree at `path` (even with changes in it), then prunes the repo's worktree records.
pub fn worktree_remove(repo: &Path, path: &Path) -> Result<(), String> {
    let path = path.to_string_lossy();
    git(repo, &["worktree", "remove", "--force", &path])?;
    git(repo, &["worktree", "prune"]).map(drop)
}
