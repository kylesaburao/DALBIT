//! The progress worktree and its branch: made when missing (from the local `progress` branch, else tracking
//! `origin/progress`, else a new orphan branch), committed when its files changed, and pushed when ahead of
//! `origin/progress`. A rejected push fetches, rebases the flush's own commits (each writer appends only its own
//! files, so they can't conflict) and tries again a bounded number of times. Never a force push, never a merge.

use std::path::Path;

use super::FlushError;
use super::copy::PROGRESS_DIR;
use super::git::{self, GitOutput};
use crate::journal::JOURNAL_EXTENSION;

/// The branch the events go to.
pub const BRANCH: &str = "progress";
/// The remote it is pushed to.
pub const REMOTE: &str = "origin";
/// The remote-tracking ref of [`BRANCH`].
pub const REMOTE_REF: &str = "refs/remotes/origin/progress";
/// The fetch refspec that updates [`REMOTE_REF`].
const FETCH_REFSPEC: &str = "+refs/heads/progress:refs/remotes/origin/progress";
/// The local branch's ref.
const LOCAL_REF: &str = "refs/heads/progress";
/// The upstream [`BRANCH`] tracks, as rebase and rev-list take it.
const UPSTREAM: &str = "origin/progress";
/// Pushes tried before a flush gives up (each failure but the last is followed by a fetch and a rebase).
pub const PUSH_TRIES: usize = 3;
/// `git ls-remote --exit-code`'s code when the ref doesn't exist.
const LS_REMOTE_NOT_FOUND: i32 = 2;
/// The marker of a worktree's checkout.
const DOT_GIT: &str = ".git";
/// The commit message's prefix: `progress: <n> events, <writers>`.
const MESSAGE_PREFIX: &str = "progress: ";
/// Joins the writers in the commit message.
const WRITER_SEPARATOR: &str = ", ";

/// A flush's commit.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Commit {
    /// Its sha.
    pub sha: String,
    /// Its message.
    pub message: String,
}

fn exists(dir: &Path, reference: &str) -> Result<bool, FlushError> {
    Ok(git::run(dir, &["rev-parse", "--verify", "--quiet", reference])?.success)
}

fn path_arg(path: &Path) -> Result<&str, FlushError> {
    path.to_str()
        .ok_or_else(|| FlushError::Setup(format!("{} is not UTF-8", path.display())))
}

/// Makes the progress worktree `tree` of the repository at `root` when it is missing, and checks it is on
/// [`BRANCH`].
pub fn ensure(root: &Path, tree: &Path) -> Result<(), FlushError> {
    if tree.join(DOT_GIT).exists() {
        let branch = git::ok(tree, &["symbolic-ref", "--quiet", "--short", "HEAD"])?;
        if branch != BRANCH {
            return Err(FlushError::Setup(format!(
                "{} is on {branch:?}, not {BRANCH}",
                tree.display()
            )));
        }
        return Ok(());
    }
    let tree_arg = path_arg(tree)?;
    git::ok(root, &["worktree", "prune"])?;
    if exists(root, LOCAL_REF)? {
        git::ok(root, &["worktree", "add", "--quiet", tree_arg, BRANCH])?;
        return Ok(());
    }
    let remote = git::run(root, &["ls-remote", "--exit-code", "--heads", REMOTE, BRANCH])?;
    match remote {
        GitOutput { success: true, .. } => {
            git::ok(root, &["fetch", "--quiet", REMOTE, FETCH_REFSPEC])?;
            git::ok(
                root,
                &[
                    "worktree", "add", "--quiet", "--track", "-b", BRANCH, tree_arg, UPSTREAM,
                ],
            )?;
        }
        GitOutput {
            code: Some(LS_REMOTE_NOT_FOUND),
            ..
        } => {
            git::ok(
                root,
                &["worktree", "add", "--quiet", "--orphan", "-b", BRANCH, tree_arg],
            )?;
        }
        GitOutput { stderr, .. } => {
            return Err(FlushError::Git {
                command: format!("ls-remote {REMOTE} {BRANCH}"),
                detail: stderr,
            });
        }
    }
    Ok(())
}

/// The writer of a progress file's path (`progress/<date>/<writer>.jsonl`).
fn writer_of(path: &str) -> Option<&str> {
    let name = path.strip_prefix(PROGRESS_DIR)?.rsplit('/').next()?;
    name.strip_suffix(JOURNAL_EXTENSION)?.strip_suffix('.')
}

/// Stages every change in `tree` and commits it as `progress: <n> events, <writers>`, counting the lines added;
/// none when nothing changed (an interrupted flush's copied files are committed here too).
pub fn commit(tree: &Path) -> Result<Option<Commit>, FlushError> {
    git::ok(tree, &["add", "--all"])?;
    let numstat = git::ok(tree, &["diff", "--cached", "--numstat"])?;
    if numstat.is_empty() {
        return Ok(None);
    }
    let mut events = 0_u64;
    let mut writers = std::collections::BTreeSet::new();
    for row in numstat.lines() {
        let mut cells = row.split('\t');
        events += cells.next().and_then(|added| added.parse::<u64>().ok()).unwrap_or(0);
        if let Some(writer) = cells.nth(1).and_then(writer_of) {
            writers.insert(writer.to_owned());
        }
    }
    let writers: Vec<&str> = writers.iter().map(String::as_str).collect();
    let message = format!("{MESSAGE_PREFIX}{events} events, {}", writers.join(WRITER_SEPARATOR));
    git::ok(tree, &["commit", "--quiet", "-m", &message])?;
    let sha = git::ok(tree, &["rev-parse", "HEAD"])?;
    Ok(Some(Commit { sha, message }))
}

/// Commits on the branch not yet on `origin/progress` (all of them when the remote has no branch yet).
fn ahead(tree: &Path) -> Result<u64, FlushError> {
    if !exists(tree, "HEAD")? {
        return Ok(0);
    }
    let range = if exists(tree, REMOTE_REF)? {
        format!("{UPSTREAM}..HEAD")
    } else {
        "HEAD".to_owned()
    };
    let count = git::ok(tree, &["rev-list", "--count", &range])?;
    count.parse().map_err(|_| FlushError::Git {
        command: format!("rev-list --count {range}"),
        detail: format!("not a count: {count:?}"),
    })
}

/// Pushes the branch when it is ahead of `origin/progress`; the commits pushed (0 when none were waiting).
pub fn push(tree: &Path) -> Result<u64, FlushError> {
    let mut last = String::new();
    for attempt in 1..=PUSH_TRIES {
        let waiting = ahead(tree)?;
        if waiting == 0 {
            return Ok(0);
        }
        let pushed = git::run(tree, &["push", "--quiet", "--set-upstream", REMOTE, BRANCH])?;
        if pushed.success {
            return Ok(waiting);
        }
        last = pushed.stderr;
        if attempt == PUSH_TRIES {
            break;
        }
        git::ok(tree, &["fetch", "--quiet", REMOTE, FETCH_REFSPEC])?;
        let rebased = git::run(tree, &["rebase", "--quiet", UPSTREAM])?;
        if !rebased.success {
            let _ = git::run(tree, &["rebase", "--abort"]);
            return Err(FlushError::Git {
                command: format!("rebase {UPSTREAM}"),
                detail: rebased.stderr,
            });
        }
    }
    Err(FlushError::Git {
        command: format!("push {REMOTE} {BRANCH} ({PUSH_TRIES} tries)"),
        detail: last,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_progress_path_names_its_writer() {
        assert_eq!(writer_of("progress/2026-11-11/b4.jsonl"), Some("b4"));
        assert_eq!(writer_of("progress/2026-11-11/run_suites.jsonl"), Some("run_suites"));
        assert_eq!(writer_of("README"), None);
    }
}
