//! The selection, pure: from changed paths (relative to the workspace root, `/` between components) to the crates to
//! test, with the line `check.sh` prints and the `cargo test` arguments.
//!
//! - A workspace-wide file ([`EVERYTHING_FILES`], matched whole) tests everything, except a change to the manifest
//!   and lock that only adds crates ([`crate::additive`]): that changes the added crates.
//! - A path inside a crate's folder (by whole components, the deepest folder that holds it) changes that crate.
//! - A wrapper in [`WRAPPERS_DIR`] changes the crate its [`CRATE_KEY`] line names, when that is a workspace crate.
//! - Any other path (the README, a wrapper naming no crate) changes nothing.
//! - Every crate that depends on a changed crate, transitively by path dependencies of any kind, is tested with it.
//! - **Meet** ([`meet`]): after a rebase onto a moved main, the crates both main's changes and the branch's reach, each
//!   reach being its selection's crates (a data-only selection reaches its one crate): a crate that is, or depends on,
//!   a crate each side changed. A side that reaches everything leaves the other's reach; no crate in common selects none.
//! - **Data only:** when every changed path is a file in [`crate::data::MAP`] that names its programs, all of one
//!   crate, only those programs are tested (`--test` each). A Rust source, a manifest or lock, `check.sh`, an unmapped file, a file the map tests whole, files of
//!   two crates, or data mixed with code take the rules above.

use std::collections::{BTreeMap, BTreeSet};

use crate::additive::{self, LOCK_FILE, MANIFEST_FILE, Versions};
use crate::data::{self, Readers};
use crate::metadata::Workspace;

/// The workspace-wide files, relative to the workspace root, the one home of the list: a change to any of them tests
/// everything, except a change to the first two that only adds crates. The shared build files are the manifest and lock,
/// the toolchain, cargo's config, rustfmt's and clippy's, and `check.sh`.
pub const EVERYTHING_FILES: [&str; 8] = [
    MANIFEST_FILE,
    LOCK_FILE,
    "rust-toolchain.toml",
    ".cargo/config.toml",
    ".cargo/config",
    "rustfmt.toml",
    "clippy.toml",
    "check.sh",
];
/// The folder of the zsh wrappers that build and run a crate's binary.
pub const WRAPPERS_DIR: &str = "bin";
/// Starts a wrapper's line naming the crate it builds (`CRATE=whichsuites`).
pub const CRATE_KEY: &str = "CRATE=";
/// The reason printed for a forced run of everything.
pub const ALL_REASON: &str = "--all";
/// Separates a relative path's components.
const SEPARATOR: char = '/';
/// Ends a wrapper's crate value early: a shell comment.
const COMMENT: char = '#';
/// The quotes a wrapper's crate value may sit in.
const QUOTES: [char; 2] = ['"', '\''];
/// Starts every selection's line.
const TESTING: &str = "testing";
/// The line's word for everything.
const EVERYTHING: &str = "everything";
/// The line when no crate changed.
const NOTHING_LINE: &str = "testing nothing (no crate changed)";
/// Follows the workspace-wide files in an everything reason.
const CHANGED_SUFFIX: &str = "changed";
/// Joins the changed files and why their change is more than added crates.
const REASON_SEPARATOR: &str = ": ";
/// Joins crate names and file names in the line.
const LIST_SEPARATOR: &str = ", ";
/// Stands for an empty list in the line.
const NONE: &str = "none";
/// `cargo test`'s argument for every workspace crate.
const WORKSPACE_ARG: &str = "--workspace";
/// `cargo test`'s argument before one crate's name.
const PACKAGE_ARG: &str = "-p";
/// `cargo test`'s argument before one test program's name.
const TEST_ARG: &str = "--test";
/// The line's words before the data-only files.
const DATA_ONLY: &str = "data only";
/// The line's words after a meet's crates.
const MEET_NOTE: &str = "meet: the crates main's and the branch's changes both reach";
/// The line when the two changes reach no crate in common.
const MEET_NOTHING_LINE: &str = "testing nothing (meet: main's and the branch's changes reach no crate in common)";
/// The reason when both changes reach every crate.
const MEET_EVERYTHING_REASON: &str = "meet: main's and the branch's changes each reach every crate";

/// What to test.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Selection {
    /// Every crate, and why.
    Everything {
        /// `--all`, the workspace-wide files that changed, or why the changed paths aren't known.
        reason: String,
    },
    /// No crate changed: no `cargo test`.
    Nothing,
    /// The changed crates and the crates that depend on them, each sorted by name.
    Crates {
        /// The crates a changed path lies in, or a changed wrapper names.
        changed: BTreeSet<String>,
        /// The crates that depend on a changed crate, transitively, and didn't change themselves.
        dependents: BTreeSet<String>,
    },
    /// The crates both main's changes and the branch's reach ([`meet`]); empty when they share none.
    Meet {
        /// The crates, sorted by name.
        crates: BTreeSet<String>,
    },
    /// A data-only change ([`crate::data`]): one crate's programs that read the changed files.
    Programs {
        /// The crate.
        krate: String,
        /// The test programs, sorted.
        programs: BTreeSet<String>,
        /// The changed files, sorted.
        files: BTreeSet<String>,
    },
}

impl Selection {
    /// The line `check.sh` prints after `check.sh: `.
    pub fn line(&self) -> String {
        match self {
            Selection::Everything { reason } => format!("{TESTING} {EVERYTHING} ({reason})"),
            Selection::Nothing => NOTHING_LINE.to_owned(),
            Selection::Crates { changed, dependents } => format!(
                "{TESTING} {} (changed: {}; reverse dependents: {})",
                list(&self.crates()),
                list(changed),
                list(dependents)
            ),
            Selection::Meet { crates } if crates.is_empty() => MEET_NOTHING_LINE.to_owned(),
            Selection::Meet { crates } => format!("{TESTING} {} ({MEET_NOTE})", list(crates)),
            Selection::Programs { krate, programs, files } => format!(
                "{TESTING} {krate} {TEST_ARG} {} ({DATA_ONLY}: {})",
                list(programs),
                list(files)
            ),
        }
    }

    /// The arguments after `cargo test`: none for nothing, `--workspace` for everything, else `-p <crate>` per crate.
    pub fn test_args(&self) -> Vec<String> {
        match self {
            Selection::Everything { .. } => vec![WORKSPACE_ARG.to_owned()],
            Selection::Nothing => Vec::new(),
            Selection::Crates { .. } | Selection::Meet { .. } => self
                .crates()
                .iter()
                .flat_map(|name| [PACKAGE_ARG.to_owned(), name.clone()])
                .collect(),
            Selection::Programs { krate, programs, .. } => [PACKAGE_ARG.to_owned(), krate.clone()]
                .into_iter()
                .chain(programs.iter().flat_map(|name| [TEST_ARG.to_owned(), name.clone()]))
                .collect(),
        }
    }

    /// The crates `-p` names, sorted: changed and dependents together.
    fn crates(&self) -> BTreeSet<String> {
        match self {
            Selection::Crates { changed, dependents } => changed.union(dependents).cloned().collect(),
            Selection::Meet { crates } => crates.clone(),
            _ => BTreeSet::new(),
        }
    }
}

fn list<'a>(names: impl IntoIterator<Item = &'a String>) -> String {
    let names: Vec<&str> = names.into_iter().map(String::as_str).collect();
    if names.is_empty() {
        NONE.to_owned()
    } else {
        names.join(LIST_SEPARATOR)
    }
}

/// Selects for `changed` (paths relative to the workspace root). `wrapper_text` reads a wrapper's text by its path, or
/// None when it is gone; `versions` reads a workspace-wide file's text at the base and in the working tree, or None
/// when either can't be read.
pub fn select(
    workspace: &Workspace,
    changed: &[String],
    wrapper_text: impl Fn(&str) -> Option<String>,
    versions: impl Fn(&str) -> Option<Versions>,
) -> Selection {
    if let Some(selection) = data_only(changed) {
        return selection;
    }
    let mut wide: Vec<&str> = changed
        .iter()
        .map(String::as_str)
        .filter(|path| EVERYTHING_FILES.contains(path))
        .collect();
    let mut hit = BTreeSet::new();
    if !wide.is_empty() {
        wide.sort_unstable();
        wide.dedup();
        let reason = format!("{} {CHANGED_SUFFIX}", wide.join(LIST_SEPARATOR));
        if wide.iter().any(|file| ![MANIFEST_FILE, LOCK_FILE].contains(file)) {
            return Selection::Everything { reason };
        }
        match additive::added_crates(workspace, &wide, versions) {
            Ok(added) => hit = added,
            Err(why) => {
                return Selection::Everything {
                    reason: format!("{reason}{REASON_SEPARATOR}{why}"),
                };
            }
        }
    }
    let names: BTreeSet<&str> = workspace.crates.iter().map(|krate| krate.name.as_str()).collect();
    for path in changed {
        if let Some(name) = crate_of(workspace, path) {
            hit.insert(name.to_owned());
        } else if in_dir(path, WRAPPERS_DIR)
            && let Some(name) = wrapper_text(path).as_deref().and_then(wrapper_crate)
            && names.contains(name.as_str())
        {
            hit.insert(name);
        }
    }
    if hit.is_empty() {
        return Selection::Nothing;
    }
    let dependents = reverse_dependents(workspace, &hit);
    Selection::Crates {
        changed: hit,
        dependents,
    }
}

/// The crates a selection reaches: None for every crate, else the set (a data-only selection reaches its one crate).
fn reach(selection: &Selection) -> Option<BTreeSet<String>> {
    match selection {
        Selection::Everything { .. } => None,
        Selection::Nothing => Some(BTreeSet::new()),
        Selection::Programs { krate, .. } => Some(BTreeSet::from([krate.clone()])),
        Selection::Crates { .. } | Selection::Meet { .. } => Some(selection.crates()),
    }
}

/// The crates both selections reach: each side's changed crates and their reverse dependents, intersected. A side that
/// reaches everything leaves the other's reach; two that do select everything.
pub fn meet(main: &Selection, branch: &Selection) -> Selection {
    match (reach(main), reach(branch)) {
        (None, None) => Selection::Everything {
            reason: MEET_EVERYTHING_REASON.to_owned(),
        },
        (None, Some(crates)) | (Some(crates), None) => Selection::Meet { crates },
        (Some(main), Some(branch)) => Selection::Meet {
            crates: main.intersection(&branch).cloned().collect(),
        },
    }
}

/// The data-only selection when every path is a mapped file naming its programs, all of one crate (module doc).
fn data_only(changed: &[String]) -> Option<Selection> {
    let mut krate: Option<&str> = None;
    let mut programs = BTreeSet::new();
    for path in changed {
        let entry = data::entry(path)?;
        let Readers::Programs(names) = entry.readers else {
            return None;
        };
        if krate.is_some_and(|name| name != entry.krate) {
            return None;
        }
        krate = Some(entry.krate);
        programs.extend(names.iter().map(|name| (*name).to_owned()));
    }
    Some(Selection::Programs {
        krate: krate?.to_owned(),
        programs,
        files: changed.iter().cloned().collect(),
    })
}

/// The crate whose folder holds `path`, the deepest when folders nest.
fn crate_of<'a>(workspace: &'a Workspace, path: &str) -> Option<&'a str> {
    workspace
        .crates
        .iter()
        .filter(|krate| in_dir(path, &krate.dir))
        .max_by_key(|krate| krate.dir.len())
        .map(|krate| krate.name.as_str())
}

/// Whether `path` lies inside folder `dir`, by whole components.
fn in_dir(path: &str, dir: &str) -> bool {
    !dir.is_empty() && path.strip_prefix(dir).is_some_and(|rest| rest.starts_with(SEPARATOR))
}

/// The crate a wrapper's [`CRATE_KEY`] line names: its value up to whitespace or a comment, unquoted.
pub fn wrapper_crate(text: &str) -> Option<String> {
    text.lines().find_map(|line| {
        let value = line.trim_start().strip_prefix(CRATE_KEY)?;
        let value = value.split(|c: char| c.is_whitespace() || c == COMMENT).next()?;
        let value = value.trim_matches(QUOTES.as_slice());
        (!value.is_empty()).then(|| value.to_owned())
    })
}

/// The crates that depend on any of `changed`, transitively, less `changed` itself.
fn reverse_dependents(workspace: &Workspace, changed: &BTreeSet<String>) -> BTreeSet<String> {
    let by_dir: BTreeMap<&str, &str> = workspace
        .crates
        .iter()
        .map(|krate| (krate.dir.as_str(), krate.name.as_str()))
        .collect();
    let mut users: BTreeMap<&str, BTreeSet<&str>> = BTreeMap::new();
    for krate in &workspace.crates {
        for dep in &krate.deps {
            if let Some(dep_name) = by_dir.get(dep.as_str()) {
                users.entry(dep_name).or_default().insert(krate.name.as_str());
            }
        }
    }
    let mut seen: BTreeSet<&str> = changed.iter().map(String::as_str).collect();
    let mut queue: Vec<&str> = seen.iter().copied().collect();
    while let Some(name) = queue.pop() {
        for user in users.get(name).into_iter().flatten() {
            if seen.insert(user) {
                queue.push(user);
            }
        }
    }
    seen.into_iter()
        .filter(|name| !changed.contains(*name))
        .map(str::to_owned)
        .collect()
}
