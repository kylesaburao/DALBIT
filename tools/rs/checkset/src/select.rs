//! The selection, pure: from changed paths (relative to the workspace root, `/` between components) to the crates to
//! test, with the line `check.sh` prints and the `cargo test` arguments.
//!
//! - A workspace-wide file ([`EVERYTHING_FILES`], matched whole) tests everything, except a change to the manifest
//!   and lock that only adds crates ([`crate::additive`]): that changes the added crates.
//! - A path inside a crate's folder (by whole components, the deepest folder that holds it) changes that crate.
//! - A wrapper in [`WRAPPERS_DIR`] changes the crate its [`CRATE_KEY`] line names, when that is a workspace crate.
//! - A file the wrappers source ([`WRAPPER_HELPERS`]) changes the crate of every wrapper there that names it (a
//!   `KEY=<its file name>` line, [`names_helper`]).
//! - Mapped data also selects its reader crate when mixed changes require whole-crate testing.
//! - Any other path (the README, a wrapper naming no crate) changes nothing.
//! - Every crate that depends on a changed crate, transitively by path dependencies of any kind, is tested with it.
//! - **Tests only:** when every changed path is a file in a crate's [`TESTS_DIR`] (the folder right under the crate's
//!   own), the selection is [`Selection::Tests`]: the changed crates, their reverse dependents and every other crate
//!   whose test sources reach into a changed crate's [`TESTS_DIR`] (a `../<crate folder>/tests/` path in a `#[path]`,
//!   an `include_str!` or a read, [`reaches_tests`]), whose steps leave out clippy ([`Selection::steps`]).
//! - **Data only:** when every changed path is a file in [`crate::data::MAP`] that names its programs, all of one
//!   crate, only those programs are tested (`--test` each). A Rust source, a manifest or lock, `check.sh`, an unmapped file, a file the map tests whole, files of
//!   two crates, or data mixed with code take the rules above.

use std::collections::{BTreeMap, BTreeSet};

use crate::additive::{self, LOCK_FILE, MANIFEST_FILE, Versions};
use crate::data::{self, Readers};
use crate::metadata::{Crate, Workspace};

/// The workspace-wide files, relative to the workspace root, the one home of the list: a change to any of them tests
/// everything, except a change to the first two that only adds crates. The shared build files are the manifest and
/// lock, the toolchain, cargo's config, rustfmt's and clippy's, and `check.sh`.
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
/// The files in [`WRAPPERS_DIR`] the wrappers source, relative to the workspace root: the checkout path helper and prebuilt cache's helper
/// (tools/rs/README.md "prebuilt"), which a wrapper that names it runs its build and run through, so the crates whose
/// wrapper tests cover it are those such wrappers name.
pub const WRAPPER_HELPERS: [&str; 2] = ["bin/prebuilt", "bin/tree_path"];
/// A crate's test folder: a change only to files in it tests without clippy.
pub const TESTS_DIR: &str = "tests";
/// The step that checks formatting (`cargo fmt --check`), and check.sh's name for it.
pub const STEP_FMT: &str = "fmt";
/// The step that lints (`cargo clippy`), and check.sh's name for it.
pub const STEP_CLIPPY: &str = "clippy";
/// The step that runs the tests (`cargo test`), and check.sh's name for it.
pub const STEP_TEST: &str = "test";
/// Joins the steps on their printed line.
pub const STEP_SEPARATOR: &str = " ";
/// Goes before a crate folder in a path from another crate's test source into it.
const PARENT_PREFIX: &str = "../";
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
/// The line's words before the tests-only files.
const TESTS_ONLY: &str = "tests only, no clippy";
/// The line's words before the crates whose tests reach a changed crate's tests.
const REACHING: &str = "tests reaching them";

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
    /// A change only to files in crates' [`TESTS_DIR`]: those crates, their reverse dependents and the crates whose
    /// tests reach into theirs, checked without clippy.
    Tests {
        /// The crates whose test files changed.
        changed: BTreeSet<String>,
        /// The crates that depend on a changed crate, transitively, and didn't change themselves.
        dependents: BTreeSet<String>,
        /// The other crates whose test sources reach into a changed crate's [`TESTS_DIR`].
        reaching: BTreeSet<String>,
        /// The changed files, sorted.
        files: BTreeSet<String>,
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
            Selection::Tests {
                dependents,
                reaching,
                files,
                ..
            } => format!(
                "{TESTING} {} ({TESTS_ONLY}: {}; reverse dependents: {}; {REACHING}: {})",
                list(&self.crates()),
                list(files),
                list(dependents),
                list(reaching)
            ),
            Selection::Programs { krate, programs, files } => format!(
                "{TESTING} {krate} {TEST_ARG} {} ({DATA_ONLY}: {})",
                list(programs),
                list(files)
            ),
        }
    }

    /// The steps check.sh runs, in order: none for nothing, fmt and test for tests only, else fmt, clippy and test.
    pub fn steps(&self) -> &'static [&'static str] {
        match self {
            Selection::Nothing => &[],
            Selection::Tests { .. } => &[STEP_FMT, STEP_TEST],
            _ => &[STEP_FMT, STEP_CLIPPY, STEP_TEST],
        }
    }

    /// What the binary prints for check.sh, each line ended by a newline: [`Self::line`], the [`Self::steps`] on one
    /// line joined by [`STEP_SEPARATOR`], then the [`Self::test_args`] one per line.
    pub fn output(&self) -> String {
        let mut lines = vec![self.line(), self.steps().join(STEP_SEPARATOR)];
        lines.extend(self.test_args());
        lines.iter().map(|line| format!("{line}\n")).collect()
    }

    /// The arguments after `cargo test`: none for nothing, `--workspace` for everything, else `-p <crate>` per crate.
    pub fn test_args(&self) -> Vec<String> {
        match self {
            Selection::Everything { .. } => vec![WORKSPACE_ARG.to_owned()],
            Selection::Nothing => Vec::new(),
            Selection::Crates { .. } | Selection::Tests { .. } => self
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
            Selection::Tests {
                changed,
                dependents,
                reaching,
                ..
            } => changed.iter().chain(dependents).chain(reaching).cloned().collect(),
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

/// Selects for `changed` (paths relative to the workspace root). `wrappers` is every file in [`WRAPPERS_DIR`], by its
/// path; `wrapper_text` reads a wrapper's text by its path, or None when it is gone; `versions` reads a workspace-wide
/// file's text at the base and in the working tree, or None when either can't be read; `test_sources` reads the texts
/// of the Rust files in a crate's [`TESTS_DIR`], by the crate's folder (called only for a tests-only change).
pub fn select(
    workspace: &Workspace,
    changed: &[String],
    wrappers: &[String],
    wrapper_text: impl Fn(&str) -> Option<String>,
    versions: impl Fn(&str) -> Option<Versions>,
    test_sources: impl Fn(&str) -> Vec<String>,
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
    let named = |path: &str| {
        wrapper_text(path)
            .as_deref()
            .and_then(wrapper_crate)
            .filter(|name| names.contains(name.as_str()))
    };
    for path in changed {
        if let Some(entry) = data::entry(path) {
            hit.insert(entry.krate.to_owned());
        }
        if let Some(name) = crate_of(workspace, path) {
            hit.insert(name.to_owned());
        } else if WRAPPER_HELPERS.contains(&path.as_str()) {
            hit.extend(
                wrappers
                    .iter()
                    .filter(|wrapper| wrapper_text(wrapper).is_some_and(|text| names_helper(&text, path)))
                    .filter_map(|wrapper| named(wrapper)),
            );
        } else if in_dir(path, WRAPPERS_DIR)
            && let Some(name) = named(path)
        {
            hit.insert(name);
        }
    }
    if hit.is_empty() {
        return Selection::Nothing;
    }
    let dependents = reverse_dependents(workspace, &hit);
    if changed.iter().all(|path| in_tests(workspace, path)) {
        let reaching = workspace
            .crates
            .iter()
            .filter(|krate| !hit.contains(&krate.name) && !dependents.contains(&krate.name))
            .filter(|krate| {
                let sources = test_sources(&krate.dir);
                workspace
                    .crates
                    .iter()
                    .filter(|target| hit.contains(&target.name))
                    .any(|target| sources.iter().any(|text| reaches_tests(text, &target.dir)))
            })
            .map(|krate| krate.name.clone())
            .collect();
        return Selection::Tests {
            changed: hit,
            dependents,
            reaching,
            files: changed.iter().cloned().collect(),
        };
    }
    Selection::Crates {
        changed: hit,
        dependents,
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
fn crate_at<'a>(workspace: &'a Workspace, path: &str) -> Option<&'a Crate> {
    workspace
        .crates
        .iter()
        .filter(|krate| in_dir(path, &krate.dir))
        .max_by_key(|krate| krate.dir.len())
}

/// The name of the crate whose folder holds `path` ([`crate_at`]).
fn crate_of<'a>(workspace: &'a Workspace, path: &str) -> Option<&'a str> {
    crate_at(workspace, path).map(|krate| krate.name.as_str())
}

/// Whether `path` is a file in its crate's [`TESTS_DIR`] (at any depth there).
fn in_tests(workspace: &Workspace, path: &str) -> bool {
    crate_at(workspace, path)
        .and_then(|krate| path.strip_prefix(krate.dir.as_str()))
        .and_then(|rest| rest.strip_prefix(SEPARATOR))
        .is_some_and(|rest| in_dir(rest, TESTS_DIR))
}

/// Whether a test source's `text` names a path into the [`TESTS_DIR`] of the crate in folder `dir`:
/// `../<dir>/tests/`, as a `#[path]` from a test folder or a path from another crate's folder writes it.
pub fn reaches_tests(text: &str, dir: &str) -> bool {
    text.contains(&format!("{PARENT_PREFIX}{dir}{SEPARATOR}{TESTS_DIR}{SEPARATOR}"))
}

/// Whether `path` lies inside folder `dir`, by whole components.
fn in_dir(path: &str, dir: &str) -> bool {
    !dir.is_empty() && path.strip_prefix(dir).is_some_and(|rest| rest.starts_with(SEPARATOR))
}

/// Whether a wrapper's text names helper `path` (a [`WRAPPER_HELPERS`] entry): a `KEY=<its file name>` line, the
/// value up to whitespace or a comment, unquoted.
pub fn names_helper(text: &str, path: &str) -> bool {
    let file = path.rsplit(SEPARATOR).next().unwrap_or(path);
    text.lines().any(|line| {
        line.split_once('=').is_some_and(|(key, value)| {
            !key.trim_start().is_empty()
                && !key.contains(char::is_whitespace)
                && value
                    .split(|c: char| c.is_whitespace() || c == COMMENT)
                    .next()
                    .is_some_and(|value| value.trim_matches(QUOTES.as_slice()) == file)
        })
    })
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
