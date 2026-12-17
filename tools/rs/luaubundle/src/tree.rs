//! The private tree a bundle runs in (luau_bundle.py `mirror`): a temporary folder holding a copy of the repo's top
//! folder the script's virtual path is under, symlinks replaced by copies of their targets.

use std::fs;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};

use crate::{Error, Result};

/// The prefix of a bundle's private folder (luau_bundle.py `TEMP_PREFIX`).
pub const TEMP_PREFIX: &str = "luau_bundle-";

/// A private temporary folder, removed when dropped.
#[derive(Debug)]
pub struct TempDir(PathBuf);

impl TempDir {
    /// A new empty folder in the system's temporary folder, named `prefix`, this process's id and a serial.
    pub fn new(prefix: &str) -> Result<Self> {
        Self::new_in(&std::env::temp_dir(), prefix)
    }

    /// Keep staged writes on the same filesystem as their destination.
    pub fn new_in(parent: &Path, prefix: &str) -> Result<Self> {
        static SERIAL: AtomicUsize = AtomicUsize::new(0);
        let name = format!(
            "{prefix}{}-{}",
            std::process::id(),
            SERIAL.fetch_add(1, Ordering::Relaxed)
        );
        let path = parent.join(name);
        fs::create_dir(&path).map_err(|e| Error(format!("cannot make {}: {e}", path.display())))?;
        Ok(Self(path))
    }

    /// Transfer cleanup to the caller when a failed restore leaves the only backup here.
    #[must_use]
    pub fn keep(mut self) -> PathBuf {
        std::mem::take(&mut self.0)
    }

    /// The folder.
    #[must_use]
    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        // Best-effort cleanup after errors and successful runs alike.
        if !self.0.as_os_str().is_empty() {
            let _ = fs::remove_dir_all(&self.0);
        }
    }
}

/// Copies the repo's top folder that `virtual_rel` (repo-relative) is under into `root` and returns the script's path
/// there, `root/<virtual_rel>`, with its parent folder made.
pub fn mirror(repo: &Path, root: &Path, virtual_rel: &Path) -> Result<PathBuf> {
    let Some(top) = virtual_rel.components().next() else {
        return Err(Error(format!("{} has no folder", virtual_rel.display())));
    };
    copy_tree(&repo.join(top), &root.join(top))?;
    let script = root.join(virtual_rel);
    if let Some(parent) = script.parent() {
        fs::create_dir_all(parent).map_err(|e| Error(format!("cannot make {}: {e}", parent.display())))?;
    }
    Ok(script)
}

/// Mirror an already resolved dependency inventory with the same relative paths and link
/// semantics as [`mirror`]. The caller owns dependency discovery and any full-tree fallback.
pub fn mirror_files<'a>(repo: &Path, root: &Path, files: impl IntoIterator<Item = &'a Path>) -> Result<usize> {
    let mut copied = 0;
    for path in files {
        if !path.components().all(|c| matches!(c, std::path::Component::Normal(_))) {
            return Err(Error(format!("expected repo-relative input {}", path.display())));
        }
        let file = root.join(path);
        if let Some(parent) = file.parent() {
            fs::create_dir_all(parent).map_err(|e| Error(format!("{}: {e}", parent.display())))?;
        }
        fs::copy(repo.join(path), file).map_err(|e| Error(format!("cannot snapshot {}: {e}", path.display())))?;
        copied += 1;
    }
    Ok(copied)
}

/// Copies the folder `from` to `to` with every symlink replaced by a copy of what it resolves to, since luau's require
/// resolves no symlink (`std::fs::copy` clones each file on APFS, so the copy shares disk blocks until written).
pub fn copy_tree(from: &Path, to: &Path) -> Result<()> {
    let fail = |p: &Path, e: std::io::Error| Error(format!("cannot copy {}: {e}", p.display()));
    fs::create_dir_all(to).map_err(|e| fail(to, e))?;
    for entry in fs::read_dir(from).map_err(|e| fail(from, e))? {
        let entry = entry.map_err(|e| fail(from, e))?;
        let source = entry.path();
        let target = to.join(entry.file_name());
        if fs::metadata(&source).map_err(|e| fail(&source, e))?.is_dir() {
            copy_tree(&source, &target)?;
        } else {
            fs::copy(&source, &target).map_err(|e| fail(&source, e))?;
        }
    }
    Ok(())
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    /// The repo: three folders above this crate's.
    pub(crate) fn repo() -> PathBuf {
        Path::new(env!("CARGO_MANIFEST_DIR"))
            .ancestors()
            .nth(3)
            .unwrap_or(Path::new("."))
            .to_path_buf()
    }

    #[test]
    fn a_mirror_copies_the_top_folder_through_links() {
        let repo = TempDir::new("luaubundle-test-repo-").unwrap_or_else(|e| panic!("{e}"));
        let top = repo.path().join("top/sub");
        fs::create_dir_all(&top).unwrap_or_else(|e| panic!("{e}"));
        fs::write(top.join("a.luau"), "a").unwrap_or_else(|e| panic!("{e}"));
        std::os::unix::fs::symlink("a.luau", top.join("b.luau")).unwrap_or_else(|e| panic!("{e}"));
        let root = TempDir::new("luaubundle-test-root-").unwrap_or_else(|e| panic!("{e}"));
        let subset = TempDir::new("luaubundle-subset-").unwrap_or_else(|e| panic!("{e}"));
        let alias = Path::new("top/sub/b.luau");
        assert_eq!(
            mirror_files(repo.path(), subset.path(), [alias]).unwrap_or_else(|e| panic!("{e}")),
            1
        );
        assert_eq!(
            fs::read_to_string(subset.path().join(alias)).unwrap_or_else(|e| panic!("{e}")),
            "a"
        );
        assert!(!subset.path().join("top/sub/a.luau").exists());
        let script = mirror(repo.path(), root.path(), Path::new("top/tests/x.luau")).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(script, root.path().join("top/tests/x.luau"));
        assert!(script.parent().is_some_and(Path::is_dir));
        let copied = root.path().join("top/sub/b.luau");
        assert!(
            !fs::symlink_metadata(&copied)
                .unwrap_or_else(|e| panic!("{e}"))
                .is_symlink()
        );
        assert_eq!(fs::read_to_string(copied).unwrap_or_else(|e| panic!("{e}")), "a");
    }
}
