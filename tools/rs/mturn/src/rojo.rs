//! The Rojo folder check: a range is risky only when a directory vanishes anywhere in the tree, which crashes a
//! running `rojo serve` (docs/ops/rules.md "Tooling is Rust" source, docs/ops/rojo.md "Rojo quirks").
//! That covers a folder deleted, a folder's last file removed and `Mod/init.luau` swapped for `Mod.luau`. Ignored
//! paths count too, since Rojo watches them. A file delete or rename that leaves its folder is safe.

use std::collections::BTreeSet;
use std::path::Path;

use crate::git;

/// The object type git reports for a directory.
const TREE: &str = "tree";

/// The directories that exist at `base` and no longer exist at `head`, sorted, each once.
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
