//! [`code_closure_of`] and [`code_dirs_of`]: the source folders a crate's code hash covers, read from the manifests, so
//! a `build.rs` never lists them by hand. A crate's nodes run its dependencies' code (their values, their geometry), so
//! its code hash covers the whole build path: its own `src` and that of every path dependency it reaches through
//! `[dependencies]` and `[target.<cfg>.dependencies]` (not dev- or build-dependencies, which never run in a node).

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

use crate::error::CacheError;
use crate::manifest::{self, Dep, Manifest};

/// A crate's manifest, in its folder.
pub const CARGO_TOML: &str = "Cargo.toml";
/// A crate's source folder, in its folder.
pub const SRC_DIR: &str = "src";
/// The variable Cargo sets to a crate's folder for its build script and tests. A build script reads it when it runs
/// (`std::env::var`), never through `env!`, which bakes in the path of whichever checkout compiled the script: a target
/// dir shared by several checkouts reuses that script for all of them.
pub const MANIFEST_DIR_VAR: &str = "CARGO_MANIFEST_DIR";

/// What [`code_closure_of`] found.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CodeClosure {
    /// The `src` folder of the crate and of every crate in its path-dependency closure, each once, sorted.
    pub dirs: Vec<PathBuf>,
    /// Every manifest read (the closure's, and the workspace root's when a dependency inherits from it), each once,
    /// sorted: a `build.rs` reruns when one changes, so a new path dependency joins the hash.
    pub manifests: Vec<PathBuf>,
}

/// The crate at `manifest_dir` (its `CARGO_MANIFEST_DIR`) and its transitive path dependencies: every `path = ".."`
/// entry under `[dependencies]` and `[target.<cfg>.dependencies]`, in tables or inline, and every `name.workspace =
/// true` whose `[workspace.dependencies]` entry in the workspace root has a path. Folders are canonical, so each
/// crate appears once however it is reached, and sorted, so every worktree hashes them in the same order (the hash
/// holds no absolute path). A manifest it can't read with certainty, a missing folder, or a workspace dependency with
/// no workspace root or no entry there, is an error.
pub fn code_closure_of(manifest_dir: &Path) -> Result<CodeClosure, CacheError> {
    let mut crates = BTreeSet::new();
    let mut manifests = BTreeSet::new();
    let mut root: Option<WorkspaceRoot> = None;
    let mut todo = vec![canonical(manifest_dir)?];
    while let Some(dir) = todo.pop() {
        if crates.contains(&dir) {
            continue;
        }
        let file = dir.join(CARGO_TOML);
        let read = read(&file)?;
        manifests.insert(file.clone());
        for dep in &read.deps {
            let target = match (&dep.path, dep.workspace) {
                (Some(path), _) => Some(dir.join(path)),
                (None, true) => {
                    if root.is_none() {
                        let found = WorkspaceRoot::above(&dir, &file)?;
                        manifests.insert(found.file.clone());
                        root = Some(found);
                    }
                    root.as_ref().map(|r| r.path_of(dep, &file)).transpose()?.flatten()
                }
                (None, false) => None,
            };
            if let Some(target) = target {
                todo.push(canonical(&target)?);
            }
        }
        crates.insert(dir);
    }
    Ok(CodeClosure {
        dirs: crates.into_iter().map(|dir| dir.join(SRC_DIR)).collect(),
        manifests: manifests.into_iter().collect(),
    })
}

/// [`code_closure_of`]'s source folders alone: the crate's own `src` and every path dependency's, sorted and
/// deduplicated, ready for [`crate::code_hash_with_files`].
pub fn code_dirs_of(manifest_dir: &Path) -> Result<Vec<PathBuf>, CacheError> {
    Ok(code_closure_of(manifest_dir)?.dirs)
}

/// The workspace root a `workspace = true` dependency inherits from.
struct WorkspaceRoot {
    /// Its folder.
    dir: PathBuf,
    /// Its manifest.
    file: PathBuf,
    /// Its `[workspace.dependencies]`.
    deps: Vec<Dep>,
}

impl WorkspaceRoot {
    /// The nearest manifest with a `[workspace]` table at or above `dir`; `member` names the manifest that needed it.
    fn above(dir: &Path, member: &Path) -> Result<Self, CacheError> {
        for folder in dir.ancestors() {
            let file = folder.join(CARGO_TOML);
            if !file.is_file() {
                continue;
            }
            let read = read(&file)?;
            if read.is_workspace {
                return Ok(Self {
                    dir: folder.to_owned(),
                    file,
                    deps: read.workspace_deps,
                });
            }
        }
        Err(CacheError::manifest(
            member,
            None,
            "a dependency inherits from the workspace, but no workspace root is above it",
        ))
    }

    /// The folder `dep` inherits, if its entry has a path; `member` names the manifest that inherits it.
    fn path_of(&self, dep: &Dep, member: &Path) -> Result<Option<PathBuf>, CacheError> {
        let entry = self.deps.iter().find(|d| d.name == dep.name).ok_or_else(|| {
            CacheError::manifest(
                member,
                None,
                "a dependency inherits from the workspace, which doesn't list it",
            )
        })?;
        Ok(entry.path.as_ref().map(|path| self.dir.join(path)))
    }
}

/// The manifest at `file`, read.
fn read(file: &Path) -> Result<Manifest, CacheError> {
    let text = fs::read_to_string(file).map_err(|e| CacheError::io("read", file, e))?;
    manifest::parse(file, &text)
}

/// `path` canonical.
fn canonical(path: &Path) -> Result<PathBuf, CacheError> {
    fs::canonicalize(path).map_err(|e| CacheError::io("resolve", path, e))
}
