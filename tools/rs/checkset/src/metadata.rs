//! The workspace as `cargo metadata --format-version 1 --no-deps` gives it: each member crate's name, its folder and the
//! folders of its path dependencies (every kind: normal, dev and build), folders relative to the workspace root with
//! `/` between components.

use std::path::{Component, Path};

use serde::Deserialize;

use crate::error::Error;

/// The manifest's file name, whose folder is its crate's.
const MANIFEST: &str = "Cargo.toml";
/// Joins a relative folder's components.
const SEPARATOR: &str = "/";

/// One workspace crate.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Crate {
    /// The package name `cargo test -p` takes.
    pub name: String,
    /// Its folder, relative to the workspace root (`mstatus`).
    pub dir: String,
    /// Its path dependencies' folders, relative to the workspace root.
    pub deps: Vec<String>,
}

/// The workspace's crates, in metadata order.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Workspace {
    /// The workspace root, absolute, as cargo gives it.
    pub root: String,
    /// Its member crates.
    pub crates: Vec<Crate>,
}

#[derive(Deserialize)]
struct RawMetadata {
    workspace_root: String,
    packages: Vec<RawPackage>,
}

#[derive(Deserialize)]
struct RawPackage {
    name: String,
    manifest_path: String,
    dependencies: Vec<RawDependency>,
}

#[derive(Deserialize)]
struct RawDependency {
    path: Option<String>,
}

/// Reads `cargo metadata --format-version 1 --no-deps` output. A path dependency outside the workspace root is left
/// out (no workspace crate lives there); a manifest outside it is an error.
pub fn parse(json: &str) -> Result<Workspace, Error> {
    let raw: RawMetadata = serde_json::from_str(json)?;
    let root = Path::new(&raw.workspace_root);
    let mut crates = Vec::with_capacity(raw.packages.len());
    for package in raw.packages {
        let manifest = Path::new(&package.manifest_path);
        let dir = manifest_dir(manifest)
            .and_then(|dir| relative(root, dir))
            .ok_or_else(|| Error::OutsideRoot(package.manifest_path.clone()))?;
        let deps = package
            .dependencies
            .iter()
            .filter_map(|dependency| dependency.path.as_deref())
            .filter_map(|path| relative(root, Path::new(path)))
            .collect();
        crates.push(Crate {
            name: package.name,
            dir,
            deps,
        });
    }
    Ok(Workspace {
        root: raw.workspace_root,
        crates,
    })
}

/// `path` relative to `root` with `/` between its components, or None outside it.
fn relative(root: &Path, path: &Path) -> Option<String> {
    let rest = path.strip_prefix(root).ok()?;
    let mut parts = Vec::new();
    for component in rest.components() {
        match component {
            Component::Normal(part) => parts.push(part.to_str()?.to_owned()),
            _ => return None,
        }
    }
    Some(parts.join(SEPARATOR))
}

/// A manifest path's folder, when the path names a manifest file.
fn manifest_dir(manifest: &Path) -> Option<&Path> {
    if manifest.file_name()?.to_str()? == MANIFEST {
        manifest.parent()
    } else {
        None
    }
}
