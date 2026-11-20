//! A change only to crates' `tests/` files (`Selection::Tests`) over the fixture `cargo metadata` of `tests/select.rs`:
//!
//! - `a_tests_file_tests_its_crate_without_clippy`: one crate's test file tests that crate and its reverse dependents,
//!   with fmt and test and no clippy, and its line names the files. Catches clippy, or a workspace run, for a test edit.
//! - `src_tests_readme_and_mixed_changes_keep_clippy`: a `tests` folder under `src`, a test file beside a source file
//!   or the README, and a data file beside a test file each take the other rules, with clippy. Catches a test-only
//!   rule that lets a source change skip clippy.
//! - `a_crate_whose_tests_reach_the_changed_tests_is_tested`: a crate whose test sources name `../<folder>/tests/` of
//!   the changed crate is tested too, and one that names another crate's isn't.
//! - `whichsuites_reaches_suites_wrapper_tree_test`: on the real sources, a change to
//!   `suites/tests/wrapper_tree_test.rs` tests whichsuites, whose `tests/wrapper_tree_test.rs` takes it by `#[path]`
//!   (suites depends on whichsuites, so whichsuites is no reverse dependent). Catches a scan that misses a real reach.
//! - `nothing_has_no_steps`: no crate changed runs no step.
//!
//! Run: `cargo test -p checkset --test tests_only` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::Path;

use checkset::metadata::{self, Crate, Workspace};
use checkset::select::{STEP_CLIPPY, STEP_FMT, STEP_TEST, Selection, TESTS_DIR, select};
use checkset::sources::test_sources;

const FIXTURE: &str = include_str!("fixtures/metadata.json");
/// The fixture's crate with no dependents, and a leaf many crates use.
const LONE: &str = "mstatus";
const LEAF: &str = "poly";
/// The suites crate and its test file whichsuites' tests take by `#[path]`.
const SUITES: &str = "suites";
const WRAPPER_TREE_TEST: &str = "suites/tests/wrapper_tree_test.rs";
const WHICHSUITES: &str = "whichsuites";

fn workspace() -> Workspace {
    metadata::parse(FIXTURE).unwrap()
}

fn set(names: &[&str]) -> BTreeSet<String> {
    names.iter().map(|name| (*name).to_owned()).collect()
}

/// Selects for `paths` in `workspace`, each crate's test sources given by `sources` (its folder to texts).
fn pick_in(workspace: &Workspace, paths: &[&str], sources: impl Fn(&str) -> Vec<String>) -> Selection {
    let paths: Vec<String> = paths.iter().map(|path| (*path).to_owned()).collect();
    select(workspace, &paths, &[], |_| None, |_| None, sources)
}

fn pick(paths: &[&str]) -> Selection {
    pick_in(&workspace(), paths, |_| Vec::new())
}

#[test]
fn a_tests_file_tests_its_crate_without_clippy() {
    let file = "mstatus/tests/render.rs";
    let selection = pick(&[file, "mstatus/tests/fixtures/board.json"]);
    assert_eq!(
        selection,
        Selection::Tests {
            changed: set(&[LONE]),
            dependents: BTreeSet::new(),
            reaching: BTreeSet::new(),
            files: set(&[file, "mstatus/tests/fixtures/board.json"]),
        }
    );
    assert_eq!(selection.steps(), [STEP_FMT, STEP_TEST]);
    assert_eq!(selection.test_args(), ["-p", LONE]);
    assert_eq!(
        selection.line(),
        "testing mstatus (tests only, no clippy: mstatus/tests/fixtures/board.json, mstatus/tests/render.rs; \
         reverse dependents: none; tests reaching them: none)"
    );
    let Selection::Tests {
        changed, dependents, ..
    } = pick(&["poly/tests/area.rs"])
    else {
        panic!("a leaf's test file isn't tests only")
    };
    assert_eq!(changed, set(&[LEAF]));
    assert_eq!(dependents, set(&["keepout", "planar"]));
}

#[test]
fn src_tests_readme_and_mixed_changes_keep_clippy() {
    for paths in [
        &["mstatus/src/tests/render.rs"][..],
        &["mstatus/tests/render.rs", "mstatus/src/render.rs"],
        &["mstatus/tests/render.rs", "README.md"],
        &["mstatus/tests/render.rs", "mstatus/data/board.json"],
    ] {
        let selection = pick(paths);
        assert!(
            matches!(selection, Selection::Crates { .. }),
            "{paths:?}: {selection:?}"
        );
        assert_eq!(selection.steps(), [STEP_FMT, STEP_CLIPPY, STEP_TEST], "{paths:?}");
    }
}

#[test]
fn a_crate_whose_tests_reach_the_changed_tests_is_tested() {
    let sources = |dir: &str| match dir {
        "kit" => {
            vec!["const F: &str = concat!(env!(\"CARGO_MANIFEST_DIR\"), \"/../mstatus/tests/board.json\");".to_owned()]
        }
        "pyrandom" => vec!["#[path = \"../../mjob/tests/support.rs\"]\nmod support;".to_owned()],
        _ => Vec::new(),
    };
    let Selection::Tests { reaching, .. } = pick_in(&workspace(), &["mstatus/tests/render.rs"], sources) else {
        panic!("not tests only")
    };
    assert_eq!(reaching, set(&["kit"]));
}

#[test]
fn whichsuites_reaches_suites_wrapper_tree_test() {
    let mut workspace = workspace();
    workspace.crates.push(Crate {
        name: SUITES.to_owned(),
        dir: SUITES.to_owned(),
        deps: vec![WHICHSUITES.to_owned()],
    });
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("..");
    assert!(root.join(WRAPPER_TREE_TEST).is_file(), "{WRAPPER_TREE_TEST} moved");
    let selection = pick_in(&workspace, &[WRAPPER_TREE_TEST], |dir| {
        test_sources(&root.join(dir).join(TESTS_DIR))
    });
    let Selection::Tests {
        changed,
        dependents,
        reaching,
        ..
    } = &selection
    else {
        panic!("{selection:?}")
    };
    assert_eq!(changed, &set(&[SUITES]));
    assert!(dependents.is_empty(), "{dependents:?}");
    assert_eq!(reaching, &set(&[WHICHSUITES]));
    assert_eq!(selection.test_args(), ["-p", SUITES, "-p", WHICHSUITES]);
}

#[test]
fn nothing_has_no_steps() {
    assert!(pick(&["README.md"]).steps().is_empty());
}
