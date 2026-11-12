//! The Rust a suite builds ([`built_files`]). A suite whose own script sets checkset's wrapper key (`CRATE=<name>`,
//! [`wrapper_crate`]) builds that workspace crate and runs its binary, so it reads:
//! - the crate's folder;
//! - the folders of every crate it depends on, transitively, by normal and build path dependencies;
//! - the workspace-wide files ([`EVERYTHING_FILES`]) but its scripts (check.sh checks the workspace, it isn't built
//!   from; a script that runs cargo would also make run_suites never cache the suite).
//!
//! A change to any of them selects the suite: a generator's `--check` suite runs when its code changes. The workspace
//! is read from the tree's manifests ([`checkset::toml`]), never from cargo, so a test drives it with a fixture. A file
//! belongs to the deepest member folder that holds it, as checkset places it. When the manifests can't be read, or the
//! key names no member, the suite reads every file under RUST_TOOLS_PREFIX, which errs toward running more.

use std::collections::BTreeSet;

use checkset::additive::MANIFEST_FILE;
use checkset::metadata::{Crate, Workspace};
use checkset::select::{EVERYTHING_FILES, wrapper_crate};
use checkset::toml::{self, Table, Value};

use crate::consts::{RUST_TOOLS_PREFIX, SH_EXT};
use crate::py::path::{join, normpath};
use crate::tree::Tree;

/// The workspace manifest's table of the workspace.
const WORKSPACE_KEY: &str = "workspace";
/// Its list of member folders.
const MEMBERS_KEY: &str = "members";
/// A member manifest's package table.
const PACKAGE_KEY: &str = "package";
/// The package's name.
const NAME_KEY: &str = "name";
/// A dependency's path, relative to its crate's folder.
const PATH_KEY: &str = "path";
/// The dependency tables a crate's binary is built from (dev-dependencies build only its tests).
const BUILD_TABLES: [&str; 2] = ["dependencies", "build-dependencies"];
/// What a normalized path outside the workspace starts with.
const PARENT: &str = "..";

/// The workspace's folder, repo-relative (RUST_TOOLS_PREFIX without its `/`).
fn root() -> &'static str {
    RUST_TOOLS_PREFIX.trim_end_matches('/')
}

/// The repo files a suite whose own scripts are `roots` builds from, sorted; empty when no root sets the key.
pub fn built_files(tree: &Tree<'_>, roots: &BTreeSet<String>) -> BTreeSet<String> {
    let names: BTreeSet<String> = roots
        .iter()
        .filter(|root| root.ends_with(SH_EXT))
        .filter_map(|root| wrapper_crate(&tree.text(root)))
        .collect();
    if names.is_empty() {
        return BTreeSet::new();
    }
    let rust_files = tree.in_folder(root(), true);
    let Ok(workspace) = read_workspace(tree) else {
        return rust_files.into_iter().collect();
    };
    let Some(dirs) = closure(&workspace, &names) else {
        return rust_files.into_iter().collect();
    };
    let mut files: BTreeSet<String> = rust_files
        .into_iter()
        .filter(|path| owner(&workspace, path).is_some_and(|dir| dirs.contains(dir)))
        .collect();
    files.extend(
        EVERYTHING_FILES
            .iter()
            .filter(|file| !file.ends_with(SH_EXT))
            .map(|file| join(root(), file))
            .filter(|path| tree.files.contains(path)),
    );
    files
}

/// The folders of `names` and of every crate they depend on, transitively; None when a name is no member.
fn closure(workspace: &Workspace, names: &BTreeSet<String>) -> Option<BTreeSet<String>> {
    let mut stack: Vec<&Crate> = Vec::new();
    for name in names {
        stack.push(workspace.crates.iter().find(|krate| krate.name == *name)?);
    }
    let mut seen = BTreeSet::new();
    while let Some(krate) = stack.pop() {
        if !seen.insert(krate.dir.clone()) {
            continue;
        }
        stack.extend(
            workspace
                .crates
                .iter()
                .filter(|dep| krate.deps.contains(&dep.dir) && !seen.contains(&dep.dir)),
        );
    }
    Some(seen)
}

/// The folder of the deepest member holding `path` (repo-relative), relative to the workspace.
fn owner<'w>(workspace: &'w Workspace, path: &str) -> Option<&'w str> {
    let rest = path.strip_prefix(RUST_TOOLS_PREFIX)?;
    workspace
        .crates
        .iter()
        .map(|krate| krate.dir.as_str())
        .filter(|dir| rest.strip_prefix(dir).is_some_and(|tail| tail.starts_with('/')))
        .max_by_key(|dir| dir.len())
}

/// The workspace from the tree's manifests: each member's name, folder and build path dependencies' folders, all
/// relative to the workspace; the reason when a manifest can't be read.
pub fn read_workspace(tree: &Tree<'_>) -> Result<Workspace, String> {
    let top = manifest(tree, "")?;
    let members = table(&top, WORKSPACE_KEY)
        .and_then(|workspace| workspace.get(MEMBERS_KEY))
        .and_then(strings)
        .ok_or_else(|| format!("{}: no workspace members", join(root(), MANIFEST_FILE)))?;
    let mut crates = Vec::with_capacity(members.len());
    for member in members {
        let dir = normpath(&member);
        let own = manifest(tree, &dir)?;
        let name = table(&own, PACKAGE_KEY)
            .and_then(|package| package.get(NAME_KEY))
            .and_then(text)
            .ok_or_else(|| format!("{}: no package name", join(&join(root(), &dir), MANIFEST_FILE)))?;
        let deps = BUILD_TABLES
            .iter()
            .filter_map(|key| table(&own, key))
            .flat_map(|deps| deps.values())
            .filter_map(|dep| match dep {
                Value::Table(spec) => spec.get(PATH_KEY).and_then(text),
                _ => None,
            })
            .map(|path| normpath(&join(&dir, &path)))
            .filter(|path| !path.starts_with(PARENT))
            .collect();
        crates.push(Crate { name, dir, deps });
    }
    Ok(Workspace {
        root: root().to_owned(),
        crates,
    })
}

/// The manifest in the workspace's folder `dir` ("" for the workspace's own), parsed.
fn manifest(tree: &Tree<'_>, dir: &str) -> Result<Table, String> {
    let path = join(&join(root(), dir), MANIFEST_FILE);
    if !tree.files.contains(&path) {
        return Err(format!("{path}: missing"));
    }
    toml::parse(&tree.text(&path)).map_err(|why| format!("{path}: {why}"))
}

fn table<'t>(parent: &'t Table, key: &str) -> Option<&'t Table> {
    match parent.get(key) {
        Some(Value::Table(found)) => Some(found),
        _ => None,
    }
}

fn text(value: &Value) -> Option<String> {
    match value {
        Value::String(found) => Some(found.clone()),
        _ => None,
    }
}

fn strings(value: &Value) -> Option<Vec<String>> {
    match value {
        Value::Array(items) => items.iter().map(text).collect(),
        _ => None,
    }
}
