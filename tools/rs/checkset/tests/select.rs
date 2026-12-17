//! The selection over a fixture `cargo metadata` (this workspace's crates under a synthetic root `/ws/tools/rs`, plus a
//! `gate` crate depending on `cache` and `common`): one crate, a leaf with reverse dependents, the workspace-wide files,
//! the README, the bin wrappers and the helper they source, nested and manifest paths, and the printed line and
//! `cargo test` arguments.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::Path;

use checkset::data::Readers;
use checkset::metadata::{self, Crate, Workspace};
use checkset::select::{
    EVERYTHING_FILES, Selection, WRAPPER_HELPERS, WRAPPERS_DIR, names_helper, select, wrapper_crate,
};

const FIXTURE: &str = include_str!("fixtures/metadata.json");
const CODE_QUALITY: &str = "#!/bin/zsh\nset -u\nBIN_NAME=code_quality\nCRATE=gate\n";

fn workspace() -> Workspace {
    metadata::parse(FIXTURE).unwrap()
}

/// The files in the wrappers' folder a test sees.
const WRAPPER_FILES: [&str; 5] = [
    "bin/which_suites",
    "bin/code_quality",
    "bin/plain",
    "bin/stranger",
    "bin/prebuilt",
];

fn wrapper_files() -> Vec<String> {
    WRAPPER_FILES.iter().map(|path| (*path).to_owned()).collect()
}

/// The wrappers a test sees: the real `bin/which_suites` and a `bin/code_quality` naming `gate`.
fn wrappers(path: &str) -> Option<String> {
    match path {
        "bin/which_suites" => {
            Some(fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join("../bin/which_suites")).unwrap())
        }
        "bin/code_quality" => Some(CODE_QUALITY.to_owned()),
        "bin/plain" => Some("#!/bin/zsh\necho hi\n".to_owned()),
        "bin/stranger" => Some("CRATE=nosuchcrate\n".to_owned()),
        _ => None,
    }
}

fn pick(paths: &[&str]) -> Selection {
    let paths: Vec<String> = paths.iter().map(|path| (*path).to_owned()).collect();
    // No base text: a manifest or lock change can't be shown to only add crates (tests/additive.rs reads them).
    select(
        &workspace(),
        &paths,
        &wrapper_files(),
        wrappers,
        |_| None,
        |_| Vec::new(),
    )
}

fn set(names: &[&str]) -> BTreeSet<String> {
    names.iter().map(|name| (*name).to_owned()).collect()
}

fn crates(changed: &[&str], dependents: &[&str]) -> Selection {
    Selection::Crates {
        changed: set(changed),
        dependents: set(dependents),
    }
}

#[test]
fn parse_reads_names_folders_and_path_deps() {
    let workspace = workspace();
    assert_eq!(workspace.root, "/ws/tools/rs");
    assert_eq!(workspace.crates.len(), 21);
    let graph = workspace.crates.iter().find(|krate| krate.name == "graph").unwrap();
    assert_eq!(graph.dir, "graph");
    // A normal and a build dependency on cache, and common; registry dependencies have no path.
    assert_eq!(graph.deps, ["cache", "common", "cache"]);
    let core = workspace
        .crates
        .iter()
        .find(|krate| krate.name == "seoul-core")
        .unwrap();
    assert_eq!(core.dir, "seoul-core");
}

#[test]
fn parse_refuses_a_manifest_outside_the_root() {
    let json = r#"{"workspace_root":"/ws","packages":[{"name":"x","manifest_path":"/elsewhere/x/Cargo.toml","dependencies":[]}]}"#;
    assert!(metadata::parse(json).is_err());
}

#[test]
fn one_crate_without_dependents() {
    let selection = pick(&["mstatus/src/render.rs"]);
    assert_eq!(selection, crates(&["mstatus"], &[]));
    assert_eq!(
        selection.line(),
        "testing mstatus (changed: mstatus; reverse dependents: none)"
    );
    assert_eq!(selection.test_args(), ["-p", "mstatus"]);
}

#[test]
fn a_leaf_tests_every_crate_that_uses_it() {
    let selection = pick(&["common/src/runlog.rs", "common/tests/pool.rs"]);
    let dependents = [
        "datum",
        "gate",
        "graph",
        "keepout",
        "mcheck",
        "mjob",
        "mstatus",
        "seoul-core",
    ];
    assert_eq!(selection, crates(&["common"], &dependents));
    assert_eq!(
        selection.line(),
        "testing common, datum, gate, graph, keepout, mcheck, mjob, mstatus, seoul-core \
         (changed: common; reverse dependents: datum, gate, graph, keepout, mcheck, mjob, mstatus, seoul-core)"
    );
    assert_eq!(selection.test_args().len(), 2 * 9);
    assert_eq!(selection.test_args()[..4], ["-p", "common", "-p", "datum"]);
}

#[test]
fn a_changed_crate_is_not_also_a_dependent() {
    let selection = pick(&["mstatus/src/lib.rs", "common/src/lib.rs"]);
    let Selection::Crates { changed, dependents } = &selection else {
        panic!("{selection:?}")
    };
    assert_eq!(changed, &set(&["common", "mstatus"]));
    assert!(!dependents.contains("mstatus"));
    assert!(dependents.contains("seoul-core"));
}

#[test]
fn reverse_dependents_are_transitive() {
    // poly <- planar <- keepout; nothing else uses poly.
    assert_eq!(pick(&["poly/src/lib.rs"]), crates(&["poly"], &["keepout", "planar"]));
}

#[test]
fn workspace_wide_files_test_everything() {
    let selection = pick(&["Cargo.lock", "mstatus/src/render.rs"]);
    assert_eq!(
        selection,
        Selection::Everything {
            reason: "Cargo.lock changed: its base or working tree text can't be read".to_owned()
        }
    );
    assert_eq!(
        selection.line(),
        "testing everything (Cargo.lock changed: its base or working tree text can't be read)"
    );
    assert_eq!(selection.test_args(), ["--workspace"]);
    for file in EVERYTHING_FILES {
        let Selection::Everything { reason } = pick(&[file]) else {
            panic!("{file} didn't test everything")
        };
        assert!(reason.starts_with(&format!("{file} changed")), "{reason}");
    }
    assert_eq!(
        pick(&["check.sh", "Cargo.toml", "check.sh"]),
        Selection::Everything {
            reason: "Cargo.toml, check.sh changed".to_owned()
        }
    );
}

#[test]
fn a_crate_manifest_tests_its_crate_only() {
    assert_eq!(pick(&["mstatus/Cargo.toml"]), crates(&["mstatus"], &[]));
}

#[test]
fn the_readme_tests_nothing() {
    let selection = pick(&["README.md"]);
    assert_eq!(selection, Selection::Nothing);
    assert_eq!(selection.line(), "testing nothing (no crate changed)");
    assert!(selection.test_args().is_empty());
    assert_eq!(pick(&[]), Selection::Nothing);
}

#[test]
fn a_wrapper_tests_the_crate_it_names() {
    assert_eq!(pick(&["bin/which_suites"]), crates(&["whichsuites"], &[]));
    assert_eq!(pick(&["bin/code_quality"]), crates(&["gate"], &[]));
    // No CRATE line, a crate that isn't in the workspace, or a deleted wrapper: nothing.
    assert_eq!(pick(&["bin/plain"]), Selection::Nothing);
    assert_eq!(pick(&["bin/stranger"]), Selection::Nothing);
    assert_eq!(pick(&["bin/gone"]), Selection::Nothing);
}

#[test]
fn a_wrapper_helper_tests_every_crate_a_wrapper_names() {
    for helper in WRAPPER_HELPERS {
        // The real which_suites names the helper; the fixture code_quality names gate but not the helper.
        assert_eq!(pick(&[helper]), crates(&["whichsuites"], &[]));
    }
}

#[test]
fn names_helper_reads_a_key_line() {
    assert!(names_helper("PREBUILT=prebuilt  # the helper\n", "bin/prebuilt"));
    assert!(names_helper("X=1\nHELPER=\"prebuilt\"\n", "bin/prebuilt"));
    assert!(!names_helper("# the prebuilt cache\nCRATE=gate\n", "bin/prebuilt"));
    assert!(!names_helper("PREBUILT=prebuilts\n", "bin/prebuilt"));
}

#[test]
fn every_wrapper_helper_is_in_the_wrappers_folder() {
    let bin = Path::new(env!("CARGO_MANIFEST_DIR")).join("..");
    for helper in WRAPPER_HELPERS {
        assert!(
            helper.starts_with(&format!("{WRAPPERS_DIR}/")),
            "{helper} is outside {WRAPPERS_DIR}"
        );
        assert!(bin.join(helper).is_file(), "{helper} names no file");
    }
}

#[test]
fn nested_paths_map_by_whole_components() {
    assert_eq!(pick(&["checks/tables/seoul.tiers"]), crates(&["checks"], &[]));
    assert_eq!(
        pick(&["kitchen/src/lib.rs", "seoul-core-extra/x.rs", "mstatus"]),
        Selection::Nothing
    );
}

#[test]
fn wrapper_crate_reads_the_value() {
    assert_eq!(wrapper_crate("A=1\nCRATE=gate\n").as_deref(), Some("gate"));
    assert_eq!(
        wrapper_crate("  CRATE=\"gate\"  # the crate\n").as_deref(),
        Some("gate")
    );
    assert_eq!(wrapper_crate("CRATE=gate# comment\n").as_deref(), Some("gate"));
    assert_eq!(wrapper_crate("XCRATE=gate\nCRATE=\n"), None);
}

/// Brief 68 item 93's range (2842d3554) without its test edit: the sky car table and the oracle script that writes it.
const ITEM_93_DATA: [&str; 2] = [
    "seoul-facades/data/skycar_pieces.json",
    "seoul-facades/oracle/skycar_bays.js",
];
/// The test file that range also edited.
const ITEM_93_TEST: &str = "seoul-facades/tests/game_skycar_table.rs";
/// The bays page that table is made from, outside the workspace: `outside.txt`'s line as a changed path.
fn bays_page() -> String {
    let source = checkset::data::outside_sources().next().unwrap();
    format!("{}{source}", checkset::data::TOP)
}
/// The crate those files belong to.
const FACADES: &str = "seoul-facades";

/// The fixture workspace with seoul-facades added (a leaf on seoul-core, as in the workspace), for the data map's paths.
fn pick_data(paths: &[&str]) -> Selection {
    let mut workspace = workspace();
    workspace.crates.push(Crate {
        name: "plan".into(),
        dir: "plan".into(),
        deps: vec![],
    });
    workspace.crates.push(Crate {
        name: FACADES.to_owned(),
        dir: FACADES.to_owned(),
        deps: vec!["seoul-core".to_owned()],
    });
    let paths: Vec<String> = paths.iter().map(|path| (*path).to_owned()).collect();
    select(&workspace, &paths, &wrapper_files(), wrappers, |_| None, |_| Vec::new())
}

/// The data map's programs for `paths`, with the data map's programs of their entries.
fn programs_of(paths: &[&str]) -> BTreeSet<String> {
    let mut names = BTreeSet::new();
    for path in paths {
        let Readers::Programs(list) = checkset::data::entry(path).unwrap().readers else {
            panic!("{path} is tested whole")
        };
        names.extend(list.iter().map(|name| (*name).to_owned()));
    }
    names
}

#[test]
fn item_93s_data_tests_the_skycar_programs() {
    let selection = pick_data(&ITEM_93_DATA);
    let Selection::Programs { krate, programs, files } = &selection else {
        panic!("{selection:?}")
    };
    assert_eq!(krate, FACADES);
    assert_eq!(programs, &programs_of(&ITEM_93_DATA));
    assert!(programs.contains("game_skycar_table"));
    assert_eq!(files, &set(&ITEM_93_DATA));
    let args = selection.test_args();
    assert_eq!(args[..2], ["-p", FACADES]);
    assert_eq!(args.len(), 2 + 2 * programs.len());
    assert!(args[2..].chunks(2).all(|pair| pair[0] == "--test"));
    assert_eq!(
        selection.line(),
        format!(
            "testing {FACADES} --test {} (data only: {})",
            programs.iter().cloned().collect::<Vec<_>>().join(", "),
            ITEM_93_DATA.join(", ")
        )
    );
}

#[test]
fn item_93s_real_range_escalates_for_its_test_file() {
    let mut paths = ITEM_93_DATA.to_vec();
    paths.push(ITEM_93_TEST);
    assert_eq!(pick_data(&paths), crates(&[FACADES], &[]));
}

#[test]
fn data_with_a_source_file_escalates() {
    let mut paths = ITEM_93_DATA.to_vec();
    paths.push("seoul-facades/src/game/skycar/table.rs");
    assert_eq!(pick_data(&paths), crates(&[FACADES], &[]));
}

#[test]
fn the_bays_page_alone_tests_its_programs() {
    let page = bays_page();
    let selection = pick_data(&[&page]);
    let Selection::Programs { programs, files, .. } = &selection else {
        panic!("{selection:?}")
    };
    assert_eq!(programs, &programs_of(&[&page]));
    assert!(programs.contains("game_skycar_table"));
    assert_eq!(files, &set(&[&page]));
    // With the data made from it, still data only.
    assert!(matches!(
        pick_data(&[&page, ITEM_93_DATA[0]]),
        Selection::Programs { .. }
    ));
}

#[test]
fn the_shared_build_files_test_everything_and_a_readme_alone_nothing() {
    for file in [
        "Cargo.toml",
        "Cargo.lock",
        "rust-toolchain.toml",
        ".cargo/config.toml",
        ".cargo/config",
        "clippy.toml",
        "rustfmt.toml",
        "check.sh",
    ] {
        assert!(EVERYTHING_FILES.contains(&file), "{file}");
        assert!(matches!(pick(&[file]), Selection::Everything { .. }), "{file}");
    }
    assert_eq!(pick(&["README.md"]), Selection::Nothing);
}

#[test]
fn mixed_external_readers_survive_escalation() {
    let page = bays_page();
    let render = format!("{}plans/render_plan.py", checkset::data::TOP);
    assert_eq!(pick_data(&[&page, &render]), crates(&[FACADES, "plan"], &[]));
    let selected = pick_data(&[&page, &render, "checks/src/lib.rs"]).test_args();
    for reader in [FACADES, "plan", "checks"] {
        assert!(selected.iter().any(|arg| arg == reader), "{selected:?}");
    }
}
