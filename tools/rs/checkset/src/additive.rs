//! Whether a change to the workspace's `Cargo.toml` or `Cargo.lock` only adds crates, pure: from the base's and the
//! working tree's text of each file to what it added, or why the change is more than that.
//!
//! - `Cargo.toml` only adds when everything but `workspace.members` reads equal and the old members are a subset of the
//!   new ones (as plain strings; an added entry with a glob character is more than an addition).
//! - `Cargo.lock` only adds when every top-level key but `package` reads equal and every old `[[package]]` table is in
//!   the new file whole: a changed version, source, checksum or dependency list, or a removed package, is more.
//! - [`added_crates`] resolves what both files added to workspace crates: an added member by its folder, an added
//!   sourceless package by its name. One it can't resolve, an unreadable version, or no crate at all is more.

use std::collections::BTreeSet;
use std::fmt;

use crate::metadata::Workspace;
use crate::toml::{self, ParseError, Table, Value};

/// The workspace's manifest, relative to the workspace root.
pub const MANIFEST_FILE: &str = "Cargo.toml";
/// The workspace's lock file, relative to the workspace root.
pub const LOCK_FILE: &str = "Cargo.lock";
/// The workspace table of the root manifest.
const WORKSPACE: &str = "workspace";
/// The workspace's member folders.
const MEMBERS: &str = "members";
/// The lock's array of package tables.
const PACKAGE: &str = "package";
/// A lock package's name.
const NAME: &str = "name";
/// A lock package's source; a workspace (path) package has none.
const SOURCE: &str = "source";
/// The characters that make a members entry a glob.
const GLOB_CHARS: [char; 3] = ['*', '?', '['];
/// The base side's name in a reason.
const OLD_SIDE: &str = "base";
/// The working tree side's name in a reason.
const NEW_SIDE: &str = "working tree";

/// A file's text at the base and in the working tree.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Versions {
    /// The text at the base.
    pub old: String,
    /// The text in the working tree.
    pub new: String,
}

/// Why a change to `Cargo.toml` or `Cargo.lock` is more than added crates.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum NotAdditive {
    /// The file's text at the base or in the working tree can't be read.
    Missing,
    /// A version of the file isn't in the subset [`toml`] reads: base or working tree, and why.
    Unreadable(&'static str, ParseError),
    /// Something besides `workspace.members` changed in `Cargo.toml`.
    Manifest,
    /// `workspace.members` isn't an array of strings.
    MembersShape,
    /// A member was removed.
    MemberRemoved(String),
    /// An added member is a glob.
    GlobMember(String),
    /// A top-level key besides `package` changed in `Cargo.lock`, or `package` isn't an array of tables.
    LockShape,
    /// An existing lock package changed or was removed (its name).
    PackageChanged(String),
    /// An added member or workspace package names no workspace crate.
    Unresolved(String),
    /// The change added no crate.
    NoCrate,
}

impl fmt::Display for NotAdditive {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            NotAdditive::Missing => write!(f, "its base or working tree text can't be read"),
            NotAdditive::Unreadable(side, error) => write!(f, "the {side} text isn't readable TOML ({error})"),
            NotAdditive::Manifest => write!(f, "more than its members changed"),
            NotAdditive::MembersShape => write!(f, "its members aren't a list of folders"),
            NotAdditive::MemberRemoved(member) => write!(f, "member {member} removed"),
            NotAdditive::GlobMember(member) => write!(f, "added member {member} is a glob"),
            NotAdditive::LockShape => write!(f, "more than its packages changed"),
            NotAdditive::PackageChanged(name) => write!(f, "package {name} changed or removed"),
            NotAdditive::Unresolved(what) => write!(f, "added {what} is no workspace crate"),
            NotAdditive::NoCrate => write!(f, "no crate added"),
        }
    }
}

/// The workspace crates the change to `files` (each [`MANIFEST_FILE`] or [`LOCK_FILE`]) added, when adding crates is
/// all it did. `versions` reads a file's base and working tree text, or None when either can't be read.
pub fn added_crates(
    workspace: &Workspace,
    files: &[&str],
    versions: impl Fn(&str) -> Option<Versions>,
) -> Result<BTreeSet<String>, NotAdditive> {
    let mut added = BTreeSet::new();
    for file in files {
        let texts = versions(file).ok_or(NotAdditive::Missing)?;
        if *file == MANIFEST_FILE {
            for member in added_members(&texts)? {
                let krate = workspace.crates.iter().find(|krate| krate.dir == member);
                added.insert(krate.ok_or(NotAdditive::Unresolved(member))?.name.clone());
            }
        } else {
            for name in added_path_packages(&texts)? {
                if !workspace.crates.iter().any(|krate| krate.name == name) {
                    return Err(NotAdditive::Unresolved(name));
                }
                added.insert(name);
            }
        }
    }
    if added.is_empty() {
        return Err(NotAdditive::NoCrate);
    }
    Ok(added)
}

fn read_both(versions: &Versions) -> Result<(Table, Table), NotAdditive> {
    let old = toml::parse(&versions.old).map_err(|error| NotAdditive::Unreadable(OLD_SIDE, error))?;
    let new = toml::parse(&versions.new).map_err(|error| NotAdditive::Unreadable(NEW_SIDE, error))?;
    Ok((old, new))
}

/// The members `Cargo.toml`'s change added, sorted, when adding members is all it did.
pub fn added_members(manifest: &Versions) -> Result<BTreeSet<String>, NotAdditive> {
    let (mut old, mut new) = read_both(manifest)?;
    let old_members = take_members(&mut old)?;
    let new_members = take_members(&mut new)?;
    if old != new {
        return Err(NotAdditive::Manifest);
    }
    if let Some(gone) = old_members.difference(&new_members).next() {
        return Err(NotAdditive::MemberRemoved(gone.clone()));
    }
    let added: BTreeSet<String> = new_members.difference(&old_members).cloned().collect();
    if let Some(glob) = added.iter().find(|member| member.contains(GLOB_CHARS)) {
        return Err(NotAdditive::GlobMember(glob.clone()));
    }
    Ok(added)
}

/// Removes `workspace.members` from a manifest and returns its entries; none when it has none.
fn take_members(manifest: &mut Table) -> Result<BTreeSet<String>, NotAdditive> {
    let Some(Value::Table(workspace)) = manifest.get_mut(WORKSPACE) else {
        return Ok(BTreeSet::new());
    };
    match workspace.remove(MEMBERS) {
        None => Ok(BTreeSet::new()),
        Some(Value::Array(items)) => items
            .into_iter()
            .map(|item| match item {
                Value::String(member) => Ok(member),
                _ => Err(NotAdditive::MembersShape),
            })
            .collect(),
        Some(_) => Err(NotAdditive::MembersShape),
    }
}

/// The names of the workspace (sourceless) packages `Cargo.lock`'s change added, sorted, when adding packages is all
/// it did.
pub fn added_path_packages(lock: &Versions) -> Result<BTreeSet<String>, NotAdditive> {
    let (mut old, mut new) = read_both(lock)?;
    let old_packages = take_packages(&mut old)?;
    let new_packages = take_packages(&mut new)?;
    if old != new {
        return Err(NotAdditive::LockShape);
    }
    if let Some(gone) = old_packages.iter().find(|package| !new_packages.contains(package)) {
        return Err(NotAdditive::PackageChanged(package_name(gone)));
    }
    Ok(new_packages
        .iter()
        .filter(|package| !old_packages.contains(package) && !package.contains_key(SOURCE))
        .map(package_name)
        .collect())
}

/// Removes the lock's `package` array and returns its tables.
fn take_packages(lock: &mut Table) -> Result<Vec<Table>, NotAdditive> {
    match lock.remove(PACKAGE) {
        None => Ok(Vec::new()),
        Some(Value::Array(items)) => items
            .into_iter()
            .map(|item| match item {
                Value::Table(package) => Ok(package),
                _ => Err(NotAdditive::LockShape),
            })
            .collect(),
        Some(_) => Err(NotAdditive::LockShape),
    }
}

/// A lock package's name, or empty when it has none.
fn package_name(package: &Table) -> String {
    match package.get(NAME) {
        Some(Value::String(name)) => name.clone(),
        _ => String::new(),
    }
}
