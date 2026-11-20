//! The Rojo folder check: a range is risky only when a directory vanishes anywhere in the tree, which crashes a
//! running `rojo serve` (docs/ops/rules.md "Tooling is Rust" source, docs/ops/rojo.md "Rojo quirks").
//! That covers a folder deleted, a folder's last file removed and `Mod/init.luau` swapped for `Mod.luau`. Ignored
//! paths count too, since Rojo watches them. A file delete or rename that leaves its folder is safe.
//!
//! The range is the one the serve walks: from the commit MOONLIGHT's serve has now (the main checkout's HEAD, which
//! the auto-pull moves) to the commit the turn needs. [`served_head`] reads it.

use std::collections::BTreeSet;
use std::path::Path;

use crate::git;

/// The object type git reports for a directory.
const TREE: &str = "tree";

/// The commit MOONLIGHT's serve has now: the HEAD of the main checkout, the parent of the repository's common git
/// folder, as a full sha. The error is the reason it can't be read.
pub fn served_head(repo: &Path) -> Result<String, String> {
    let common = git::run(repo, &["rev-parse", "--path-format=absolute", "--git-common-dir"])?;
    let main = Path::new(common.trim())
        .parent()
        .ok_or_else(|| format!("no main checkout above {}", common.trim()))?;
    git::run(main, &["rev-parse", "--verify", "--quiet", "HEAD^{commit}"]).map(|out| out.trim().to_owned())
}

/// The commit `served` names, as a full sha, or the reason it can't be read; an option-like name is refused.
pub fn resolve_served(repo: &Path, served: &str) -> Result<String, String> {
    if served.starts_with('-') {
        return Err(format!("{served} is not a commit"));
    }
    git::run(
        repo,
        &["rev-parse", "--verify", "--quiet", &format!("{served}^{{commit}}")],
    )
    .map(|out| out.trim().to_owned())
    .map_err(|reason| {
        if reason.is_empty() {
            format!("{served} is not a commit")
        } else {
            reason
        }
    })
}

/// The directories that exist at `base` (the served commit) and no longer exist at `head`, sorted, each once.
pub fn between(top: &Path, base: &str, head: &str) -> Result<Vec<String>, String> {
    let deleted = git::run(
        top,
        &[
            "diff",
            "--name-only",
            "-z",
            "--no-renames",
            "--diff-filter=D",
            base,
            head,
        ],
    )
    .map_err(|reason| format!("cannot diff {base}..{head}: {reason}"))?;
    let parents: BTreeSet<&str> = deleted
        .split('\0')
        .filter_map(|path| path.rsplit_once('/').map(|(dir, _)| dir))
        .collect();
    Ok(parents
        .into_iter()
        .filter(|dir| !is_tree(top, head, dir))
        .map(str::to_owned)
        .collect())
}

/// Whether `dir` is a directory in the tree of `head`.
fn is_tree(top: &Path, head: &str, dir: &str) -> bool {
    git::run(top, &["cat-file", "-t", &format!("{head}:{dir}")]).is_ok_and(|kind| kind.trim() == TREE)
}
