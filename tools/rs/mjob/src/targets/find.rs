//! The machine's cargo targets for one caller: each worktree's in-tree [`IN_TREE_TARGET`] (from `git worktree list
//! --porcelain` of the caller's repo) and, in the wrappers' shared folder, each checkout's `<name>-trees/<checkout>/
//! target` (`bin/run_suites` and `bin/which_suites`: TREES_DIR, PATH_MARK, TARGET_NAME). A target is protected when
//! it belongs to the caller's checkout or to a main checkout (the repo's first worktree, or any folder whose `.git` is a
//! folder rather than a worktree's file), or is `CARGO_TARGET_DIR`. Paths are canonical, so `/tmp` and `/private/tmp`
//! and linked folders compare as one.

use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::process::Command;

/// A worktree's own cargo target, relative to it.
pub const IN_TREE_TARGET: &str = "tools/rs/target";
/// The last part of a wrapper's trees folder in the shared folder (`run_suites-trees`, `which_suites-trees`).
pub const TREES_SUFFIX: &str = "-trees";
/// A cargo target folder's name, in a worktree's `tools/rs` and in a checkout's folder in a trees folder.
pub const TARGET_NAME: &str = "target";
/// The wrappers' PATH_MARK: a checkout's folder in a trees folder is its path with this for each `/`.
pub const PATH_MARK: char = '+';
/// bin/tree_path's reversible namespace. Legacy names are discovered but always protected.
pub const TREE_PREFIX: &str = "v2";
/// The porcelain worktree list's line naming a worktree, before its path.
const WORKTREE_KEY: &str = "worktree ";
/// A main checkout's `.git` (a folder; a linked worktree's is a file).
const GIT_DIR: &str = ".git";

/// One target found: its folder, its worktree's folder, and whether it is kept whatever its age.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Found {
    /// The target folder, canonical.
    pub path: PathBuf,
    /// The checkout it builds, canonical when it exists.
    pub worktree: PathBuf,
    /// The caller's, a main checkout's or `CARGO_TARGET_DIR`.
    pub protected: bool,
}

/// The checkout holding `cwd` (`git rev-parse --show-toplevel`), canonical; `None` outside a checkout.
pub fn toplevel(cwd: &Path) -> Option<PathBuf> {
    let out = Command::new("git")
        .arg("-C")
        .arg(cwd)
        .args(["rev-parse", "--show-toplevel"])
        .output()
        .ok()?;
    let text = String::from_utf8(out.stdout).ok()?;
    let top = text.trim_end_matches('\n');
    (out.status.success() && !top.is_empty()).then(|| canonical(Path::new(top)))
}

/// The worktree paths in `git worktree list --porcelain`'s text, the main checkout first.
pub fn parse_worktrees(text: &str) -> Vec<PathBuf> {
    text.lines()
        .filter_map(|l| l.strip_prefix(WORKTREE_KEY))
        .map(PathBuf::from)
        .collect()
}

/// Every target for a caller in checkout `caller`: its repo's worktrees' in-tree targets, the per-checkout targets in
/// `shared`'s trees folders, each protected or not (the module's rule), in path order.
pub fn targets(caller: &Path, shared: Option<&Path>, own_target: Option<&Path>) -> io::Result<Vec<Found>> {
    let out = Command::new("git")
        .arg("-C")
        .arg(caller)
        .args(["worktree", "list", "--porcelain"])
        .output()?;
    if !out.status.success() {
        return Err(io::Error::other(format!(
            "git worktree list failed: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        )));
    }
    let worktrees = parse_worktrees(&String::from_utf8_lossy(&out.stdout));
    let main = worktrees.first().map(|w| canonical(w));
    let own = own_target.map(canonical);
    let mut pairs: Vec<(PathBuf, PathBuf)> = worktrees.iter().map(|w| (w.join(IN_TREE_TARGET), w.clone())).collect();
    if let Some(shared) = shared {
        pairs.extend(wrapper_targets(shared));
    }
    let mut found = BTreeMap::new();
    for (target, worktree) in pairs {
        if !is_real_folder(&target) {
            continue;
        }
        let (path, worktree) = (canonical(&target), canonical(&worktree));
        let legacy = target
            .parent()
            .and_then(Path::file_name)
            .and_then(|name| name.to_str())
            .is_some_and(|name| name.starts_with(PATH_MARK));
        let protected = legacy
            || worktree == caller
            || main.as_ref() == Some(&worktree)
            || is_real_folder(&worktree.join(GIT_DIR))
            || own.as_ref() == Some(&path);
        found.insert(
            path.clone(),
            Found {
                path,
                worktree,
                protected,
            },
        );
    }
    Ok(found.into_values().collect())
}

/// Each `<shared>/*-trees/<checkout>/target` folder with the checkout's path its folder's name stands for.
pub fn wrapper_targets(shared: &Path) -> Vec<(PathBuf, PathBuf)> {
    let mut pairs = Vec::new();
    for trees in folders(shared) {
        if !trees
            .file_name()
            .is_some_and(|n| n.to_string_lossy().ends_with(TREES_SUFFIX))
        {
            continue;
        }
        for checkout in folders(&trees) {
            let Some(name) = checkout.file_name().map(|n| n.to_string_lossy().into_owned()) else {
                continue;
            };
            if let Some(encoded) = name.strip_prefix(TREE_PREFIX).filter(|s| s.starts_with(PATH_MARK)) {
                let path = encoded.replace(PATH_MARK, "/").replace("~p", "+").replace("~t", "~");
                if path.replace('~', "~t").replace(PATH_MARK, "~p").replace('/', "+") == encoded {
                    pairs.push((checkout.join(TARGET_NAME), PathBuf::from(path)));
                }
            } else if name.starts_with(PATH_MARK) {
                pairs.push((checkout.join(TARGET_NAME), PathBuf::from(name.replace(PATH_MARK, "/"))));
            }
        }
    }
    pairs
}

/// The real folders (not links) directly in `dir`; none when it can't be read.
fn folders(dir: &Path) -> Vec<PathBuf> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Vec::new();
    };
    entries
        .flatten()
        .filter(|e| e.file_type().is_ok_and(|t| t.is_dir()))
        .map(|e| e.path())
        .collect()
}

/// Whether `path` is a folder and not a link to one.
fn is_real_folder(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok_and(|m| m.is_dir())
}

/// `path` canonical when it exists, else as given.
pub fn canonical(path: &Path) -> PathBuf {
    fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf())
}
