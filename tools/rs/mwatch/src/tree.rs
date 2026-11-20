//! The watcher's own worktree: one detached checkout, outside every served checkout and the main checkout, moved to
//! each tip and cleaned before its tools run.

use std::path::Path;

use crate::error::WatchError;
use crate::git::{Git, NO_HOOKS};

/// Puts the worktree at `tree` on `sha`, clean: added the first time (a registration whose folder is gone, as after a
/// reboot of the machine's temp folder, is pruned first), else its tracked files reset to `sha` and its untracked
/// files removed. Ignored files stay (build output the tools reuse). `repo` is the main checkout.
pub fn sync(repo: &Path, tree: &Path, sha: &str) -> Result<(), WatchError> {
    let hooks_off = |args: &[&str]| -> Vec<String> { NO_HOOKS.iter().chain(args).map(|s| (*s).to_owned()).collect() };
    let run = |dir: &Path, args: &[&str]| -> Result<(), WatchError> {
        let owned = hooks_off(args);
        let refs: Vec<&str> = owned.iter().map(String::as_str).collect();
        Git::new(dir).run(&refs).map(drop)
    };
    if tree.join(".git").exists() {
        run(tree, &["checkout", "-q", "-f", "--detach", sha])?;
        run(tree, &["clean", "-fdq"])
    } else {
        if let Some(parent) = tree.parent() {
            std::fs::create_dir_all(parent).map_err(|e| WatchError::io(format!("creating {}", parent.display()), e))?;
        }
        Git::new(repo).run(&["worktree", "prune"])?;
        let tree = tree.display().to_string();
        run(repo, &["worktree", "add", "-q", "-f", "--detach", &tree, sha])
    }
}
