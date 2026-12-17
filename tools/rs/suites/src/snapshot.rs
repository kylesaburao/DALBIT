//! One private source tree per cached run. Walk, hash and launch against the same files even when
//! a worker waits for a slot. Git and machine-dependent suites keep the original checkout and no key.

use std::collections::BTreeSet;
use std::fs;
use std::io;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Component, Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};

use crate::error::Error;
use whichsuites::closures::Repo;

#[derive(Debug)]
pub(crate) struct Snapshot(pub PathBuf);

impl Drop for Snapshot {
    fn drop(&mut self) {
        if let Err(error) = fs::remove_dir_all(&self.0) {
            eprintln!("run_suites: cannot remove {}: {error}", self.0.display());
        }
    }
}

impl Snapshot {
    pub fn capture(repo: &mut Repo, roots: &BTreeSet<String>) -> Result<Self, Error> {
        static SERIAL: AtomicUsize = AtomicUsize::new(0);
        let path = std::env::temp_dir().join(format!(
            "suites-source-{}-{}",
            std::process::id(),
            SERIAL.fetch_add(1, Ordering::Relaxed)
        ));
        fs::DirBuilder::new()
            .mode(0o700)
            .create(&path)
            .map_err(|e| Error::io("create suite snapshot", e))?;
        let tree = Self(path);
        let mut links = Vec::new();
        for file in &repo.files {
            let rel = Path::new(file);
            if !roots.iter().any(|root| rel.starts_with(root)) {
                continue;
            }
            if file.starts_with('"') || !rel.components().all(|c| matches!(c, Component::Normal(_))) {
                return Err(Error::Cache(format!("cannot snapshot {file}")));
            }
            let src = repo.path.join(rel);
            let dst = tree.0.join(rel);
            let meta = match src.symlink_metadata() {
                Err(e) if e.kind() == io::ErrorKind::NotFound => continue,
                v => v.map_err(|e| Error::io(file, e))?,
            };
            if meta.is_symlink() {
                let mut target = rel.parent().unwrap_or(Path::new("")).to_path_buf();
                let link = fs::read_link(&src).map_err(|e| Error::io(file, e))?;
                for part in link.components() {
                    match part {
                        Component::Normal(name) => target.push(name),
                        Component::CurDir => {}
                        Component::ParentDir if target.pop() => {}
                        _ => return Err(Error::Cache(format!("external link {file}"))),
                    }
                }
                links.push((dst, tree.0.join(target)));
            } else if meta.is_file() {
                copy(&src, &dst).map_err(|e| Error::io(file, e))?;
            } else {
                return Err(Error::Cache(format!("unsupported input {file}")));
            }
        }
        // Copy aliases from the private targets, so an alias cannot drift independently.
        for (dst, target) in links {
            if target.is_dir() {
                if let Some(parent) = dst.parent() {
                    fs::create_dir_all(parent).map_err(|e| Error::io(dst.display().to_string(), e))?;
                }
                std::os::unix::fs::symlink(&target, &dst).map_err(|e| Error::io(dst.display().to_string(), e))?;
            } else {
                copy(&target, &dst).map_err(|e| Error::io(dst.display().to_string(), e))?;
            }
        }
        repo.path.clone_from(&tree.0);
        repo.root = tree.0.to_string_lossy().into_owned();
        Ok(tree)
    }
}

fn copy(src: &Path, dst: &Path) -> io::Result<()> {
    if let Some(parent) = dst.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::copy(src, dst)?;
    // luau_bundle clones the tree with its modes intact and rewrites the test inside its own
    // clone. Preserve that mode. The private source is never linked to the checkout.
    if dst.extension().is_some_and(|ext| ext == "luau") {
        return Ok(());
    }
    let mut perms = dst.metadata()?.permissions();
    perms.set_readonly(true);
    fs::set_permissions(dst, perms)
}
