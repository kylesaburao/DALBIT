//! The git calls and the parse of `git worktree list --porcelain`.

use std::path::Path;
use std::process::{Command, Stdio};

/// The git program.
const GIT: &str = "git";
/// A porcelain worktree record's path line.
const WORKTREE_LINE: &str = "worktree ";
/// A porcelain worktree record's branch line.
const BRANCH_LINE: &str = "branch ";
/// Local branch refs.
pub const HEADS: &str = "refs/heads/";

/// Runs `git -C <dir> <args>` and returns its stdout, or an error naming the command, its exit and git's first
/// stderr line.
pub fn git(dir: &Path, args: &[&str]) -> Result<String, String> {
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
    Ok(String::from_utf8_lossy(&output.stdout).into_owned())
}

/// One worktree: its path and the local branch checked out in it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Worktree {
    /// The worktree's folder.
    pub path: String,
    /// The branch's short name, `None` when detached.
    pub branch: Option<String>,
}

/// The worktrees of `git worktree list --porcelain`'s text, in its order (the main checkout first).
pub fn parse_worktrees(text: &str) -> Vec<Worktree> {
    let mut worktrees: Vec<Worktree> = Vec::new();
    for line in text.lines() {
        if let Some(path) = line.strip_prefix(WORKTREE_LINE) {
            worktrees.push(Worktree {
                path: path.to_owned(),
                branch: None,
            });
        } else if let Some(reference) = line.strip_prefix(BRANCH_LINE)
            && let Some(last) = worktrees.last_mut()
        {
            last.branch = Some(reference.strip_prefix(HEADS).unwrap_or(reference).to_owned());
        }
    }
    worktrees
}

/// The worktrees of the repo holding `dir`.
pub fn worktrees(dir: &Path) -> Result<Vec<Worktree>, String> {
    git(dir, &["worktree", "list", "--porcelain"]).map(|text| parse_worktrees(&text))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_porcelain() {
        let text = "worktree /r\nHEAD aaa\nbranch refs/heads/main\n\nworktree /r-b4\nHEAD bbb\nbranch refs/heads/b4-62\n\n\
                    worktree /j/wt\nHEAD ccc\ndetached\n\n";
        let found = parse_worktrees(text);
        assert_eq!(found.len(), 3);
        assert_eq!(
            found[0],
            Worktree {
                path: "/r".to_owned(),
                branch: Some("main".to_owned())
            }
        );
        assert_eq!(found[1].branch.as_deref(), Some("b4-62"));
        assert_eq!(
            found[2],
            Worktree {
                path: "/j/wt".to_owned(),
                branch: None
            }
        );
    }
}
