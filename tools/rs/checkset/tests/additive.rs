//! A change to the workspace's `Cargo.toml` and `Cargo.lock` that only adds crates tests only them; any other change to
//! those files tests everything. The fixtures are the two files before and after b6's seoul-facades skeleton (commit
//! f44ed64d9 on b6-64-f2, which added one member and its lock package), over the metadata fixture plus that crate.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use checkset::additive::Versions;
use checkset::metadata::{self, Crate, Workspace};
use checkset::select::{Selection, select};

const METADATA: &str = include_str!("fixtures/metadata.json");
const MANIFEST_BEFORE: &str = include_str!("fixtures/facades-before.toml");
const MANIFEST_AFTER: &str = include_str!("fixtures/facades-after.toml");
const LOCK_BEFORE: &str = include_str!("fixtures/facades-before.lock");
const LOCK_AFTER: &str = include_str!("fixtures/facades-after.lock");
const NEW_CRATE: &str = "seoul-facades";

/// The metadata fixture's workspace with the skeleton's crate, which depends on cache and geom.
fn workspace() -> Workspace {
    let mut workspace = metadata::parse(METADATA).unwrap();
    workspace.crates.push(Crate {
        name: NEW_CRATE.to_owned(),
        dir: NEW_CRATE.to_owned(),
        deps: vec!["cache".to_owned(), "geom".to_owned()],
    });
    workspace
}

/// Selects for `paths` with the two files' working tree text `manifest` and `lock` over the skeleton's base.
fn pick(paths: &[&str], manifest: &str, lock: &str) -> Selection {
    pick_in(&workspace(), paths, manifest, lock)
}

/// [`pick`] over a given workspace.
fn pick_in(workspace: &Workspace, paths: &[&str], manifest: &str, lock: &str) -> Selection {
    let paths: Vec<String> = paths.iter().map(|path| (*path).to_owned()).collect();
    select(
        workspace,
        &paths,
        &[],
        |_| None,
        |file| {
            let (old, new) = match file {
                "Cargo.toml" => (MANIFEST_BEFORE, manifest),
                "Cargo.lock" => (LOCK_BEFORE, lock),
                _ => return None,
            };
            Some(Versions {
                old: old.to_owned(),
                new: new.to_owned(),
            })
        },
        |_| Vec::new(),
    )
}

const SKELETON: [&str; 3] = ["Cargo.lock", "Cargo.toml", "seoul-facades/src/lib.rs"];

fn only_new_crate() -> Selection {
    Selection::Crates {
        changed: BTreeSet::from([NEW_CRATE.to_owned()]),
        dependents: BTreeSet::new(),
    }
}

fn everything_because(selection: Selection, why: &str) {
    let Selection::Everything { reason } = selection else {
        panic!("not everything: {selection:?}")
    };
    assert!(reason.contains(why), "{reason}");
}

/// Catches: a member added to Cargo.toml testing the whole workspace instead of the new crate and its reverse
/// dependents (mstatus, given a path dependency on it here, which nothing else uses).
#[test]
fn an_added_member_tests_only_it_and_its_dependents() {
    let mut workspace = workspace();
    let user = workspace
        .crates
        .iter_mut()
        .find(|krate| krate.name == "mstatus")
        .unwrap();
    user.deps.push(NEW_CRATE.to_owned());
    let selection = pick_in(
        &workspace,
        &["Cargo.toml", "seoul-facades/Cargo.toml"],
        MANIFEST_AFTER,
        LOCK_BEFORE,
    );
    assert_eq!(
        selection,
        Selection::Crates {
            changed: BTreeSet::from([NEW_CRATE.to_owned()]),
            dependents: BTreeSet::from(["mstatus".to_owned()]),
        }
    );
    assert_eq!(
        selection.line(),
        "testing mstatus, seoul-facades (changed: seoul-facades; reverse dependents: mstatus)"
    );
}

/// Catches: b6's real skeleton (a member and its new lock package) testing everything, as it did before this rule.
#[test]
fn the_skeleton_commit_tests_only_its_crate() {
    let selection = pick(&SKELETON, MANIFEST_AFTER, LOCK_AFTER);
    assert_eq!(selection, only_new_crate());
    assert_eq!(selection.test_args(), ["-p", NEW_CRATE]);
}

/// Catches: an existing package's version bump in the lock slipping through as an addition.
#[test]
fn a_version_bump_tests_everything() {
    let lock = LOCK_AFTER.replace(
        "name = \"regex\"\nversion = \"1.13.1\"",
        "name = \"regex\"\nversion = \"1.14.0\"",
    );
    assert_ne!(lock, LOCK_AFTER);
    everything_because(
        pick(&SKELETON, MANIFEST_AFTER, &lock),
        "Cargo.lock, Cargo.toml changed: package regex changed",
    );
}

/// Catches: a dependency added to an existing package's lock entry slipping through as an addition.
#[test]
fn a_new_dependency_of_an_existing_package_tests_everything() {
    let lock = LOCK_AFTER.replace(
        "name = \"cache\"\nversion = \"0.1.0\"\ndependencies = [\n \"sha2\",\n]",
        "name = \"cache\"\nversion = \"0.1.0\"\ndependencies = [\n \"serde\",\n \"sha2\",\n]",
    );
    assert_ne!(lock, LOCK_AFTER);
    everything_because(pick(&SKELETON, MANIFEST_AFTER, &lock), "package cache changed");
}

/// Catches: a profile (or any other non-members) change in Cargo.toml riding along with an added member.
#[test]
fn a_profile_change_tests_everything() {
    let manifest = format!("{MANIFEST_AFTER}\n[profile.release]\ndebug = true\n");
    everything_because(
        pick(&SKELETON, &manifest, LOCK_AFTER),
        "Cargo.toml changed: more than its members changed",
    );
}

/// Catches: an unreadable manifest or lock (or one outside the reader's subset) being treated as an addition.
#[test]
fn an_unparseable_file_tests_everything() {
    let manifest = MANIFEST_AFTER.replace("members = [", "members = [\"unterminated,");
    everything_because(pick(&SKELETON, &manifest, LOCK_AFTER), "isn't readable TOML");
    let lock = format!("{LOCK_AFTER}\n[[package]]\nname = \"x\"\nnote = \"\"\"multi\nline\"\"\"\n");
    everything_because(pick(&SKELETON, MANIFEST_AFTER, &lock), "isn't readable TOML");
}
