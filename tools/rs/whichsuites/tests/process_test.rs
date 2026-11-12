//! The process scripts' own suites and smoke run, and the dashboard's suites, on a small fixture tree; each test is
//! named for the failure it catches.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use whichsuites::analyze::{Analysis, Tier, analyze};
use whichsuites::closures::Repo;
use whichsuites::consts::{
    BUNDLE_RUNNER, DASH_TOOLS, KIT_ENTRY, PROCESS_CRATES, PROCESS_SCRIPTS, is_dash_tool, is_full_suite_file,
};
use whichsuites::disk::Disk;
use whichsuites::patterns::Patterns;
use whichsuites::py::path::normpath;
use whichsuites::report::report_lines;
use whichsuites::tree::{Source, Tree};

const HOLD: &str = "studio/gates/hold.py";
const MACHINE_LOCK: &str = "studio/gates/machine_lock.py";
const LAND: &str = "tools/land.sh";
const PLACES: &str = "tools/director/places.sh";
const HOLD_TEST: &str = "gates/tests/hold_test.py";
const SEOUL: &str = "s/tests/seoul_x_test.py";
const SMALL: &str = "a/tests/small.luau";
const BIG: &str = "a/tests/big.luau";
const BUNDLED: &str = "b/tests/bundled.luau";
const TINY: &str = "c/tests/tiny.py";
const PROOF: &str = "d/tests/proof.sh";
const LOCK_TEST: &str = "e/tests/lock_test.py";
/// Names land.sh, as the dashboard's process view does.
const NAMES_LAND: &str = "f/tests/names_land.py";
const DASH_SERVER: &str = "tools/dash/server.py";
const DASH_PAGE: &str = "tools/dash/index.html";
const DASH_TEST: &str = "tools/dash/tests/test_server.py";
const LEAF: &str = "studio/a/Leaf.luau";

fn files() -> BTreeMap<String, String> {
    [
        (HOLD, "import json\n"),
        (MACHINE_LOCK, "import fcntl\n"),
        (LAND, "luau studio/a/Leaf.luau\n"),
        (PLACES, "echo places\n"),
        (
            "studio/gates/tests/hold_test.py",
            "import hold\nPLACES = \"tools/director/places.sh\"\n",
        ),
        ("studio/s/plan.py", "import hold\n"),
        ("studio/s/tests/seoul_x_test.py", "import plan\n"),
        ("studio/a/tests/small.luau", "print(1)\n"),
        (
            "studio/a/tests/big.luau",
            "local Leaf = require(\"../Leaf\")\nprint(Leaf)\n",
        ),
        (LEAF, "return 1\n"),
        ("studio/b/tests/bundled.luau", "print(2)\n"),
        (BUNDLE_RUNNER, "# the fixture's runner\n"),
        ("studio/c/tests/tiny.py", "print(3)\n"),
        ("studio/d/tests/proof.sh", "echo proof\n"),
        ("studio/e/tests/lock_test.py", "import machine_lock\n"),
        ("studio/f/tests/names_land.py", "LAND = \"tools/land.sh\"\n"),
        (DASH_SERVER, "import json\n"),
        (DASH_PAGE, "<html></html>\n"),
        (DASH_TEST, "import server\n"),
        ("tools/rs/suites/src/app.rs", "pub fn run() {}\n"),
        ("tools/rs/common/src/lib.rs", "pub fn one() {}\n"),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_owned(), v.to_owned()))
    .collect()
}

fn suites() -> Vec<(String, String)> {
    [
        (BIG, "luau studio/a/tests/big.luau".to_owned()),
        (SMALL, "luau studio/a/tests/small.luau".to_owned()),
        (
            BUNDLED,
            format!("python3 {BUNDLE_RUNNER} studio/b/tests/bundled.luau kit"),
        ),
        (TINY, "python3 studio/c/tests/tiny.py".to_owned()),
        (PROOF, "sh studio/d/tests/proof.sh".to_owned()),
        (LOCK_TEST, "python3 studio/e/tests/lock_test.py".to_owned()),
        (NAMES_LAND, "python3 studio/f/tests/names_land.py".to_owned()),
        (HOLD_TEST, "python3 studio/gates/tests/hold_test.py".to_owned()),
        (SEOUL, "python3 studio/s/tests/seoul_x_test.py".to_owned()),
        (DASH_TEST, format!("python3 {DASH_TEST}")),
    ]
    .into_iter()
    .map(|(n, c)| (n.to_owned(), c))
    .collect()
}

/// The fixture's files in memory, with no links.
struct Memory(BTreeMap<String, String>);

impl Source for Memory {
    fn text(&self, path: &str) -> String {
        self.0.get(path).cloned().unwrap_or_default()
    }

    fn bytes(&self, path: &str) -> std::io::Result<Vec<u8>> {
        self.0
            .get(path)
            .map(|t| t.as_bytes().to_vec())
            .ok_or_else(|| std::io::Error::from_raw_os_error(2))
    }

    fn real(&self, path: &str) -> String {
        normpath(path)
    }
}

fn analysis(changed: &[&str]) -> Analysis {
    let source = Memory(files());
    let paths: Vec<String> = source.0.keys().cloned().collect();
    let tree = Tree::new(&source, &paths);
    let p = Patterns::new().unwrap();
    let changed: Vec<String> = changed.iter().map(|c| (*c).to_owned()).collect();
    analyze(&tree, &p, &suites(), &changed, None)
}

fn picks(result: &Analysis) -> BTreeMap<String, Tier> {
    result.picks.iter().map(|p| (p.name.clone(), p.tier)).collect()
}

fn smoke() -> BTreeMap<String, Tier> {
    [SMALL, BUNDLED, TINY]
        .into_iter()
        .map(|n| (n.to_owned(), Tier::Smoke))
        .collect()
}

#[test]
fn a_process_script_runs_its_own_tests_and_the_smoke_run_not_its_readers() {
    let result = analysis(&[HOLD]);
    let mut want = smoke();
    want.insert(HOLD_TEST.to_owned(), Tier::Closure);
    assert_eq!(
        picks(&result),
        want,
        "hold.py lists a suite that reaches it through a module, or misses its own test or the smoke run"
    );
    assert!(
        result.full.is_empty() && result.unread.is_empty(),
        "hold.py asks for the full suite"
    );
    let lines = report_lines(&result);
    assert_eq!(
        lines[1],
        format!(
            "4 of {} suites: 0 direct, 1 closure, 0 kit-field, 0 folder, 3 smoke",
            suites().len()
        ),
        "the smoke count is missing"
    );
    assert!(
        lines[0].find(SMALL) < lines[0].find(HOLD_TEST),
        "the run line isn't in the suites' order: {}",
        lines[0]
    );
}

#[test]
fn land_sh_and_machine_lock_no_longer_ask_for_the_full_suite() {
    assert!(
        !is_full_suite_file(MACHINE_LOCK),
        "machine_lock.py is still shared infrastructure"
    );
    let result = analysis(&[LAND]);
    let mut want = smoke();
    want.insert(NAMES_LAND.to_owned(), Tier::Closure);
    assert!(
        picks(&result) == want && result.unread.is_empty() && result.full.is_empty(),
        "land.sh asks for the full suite, or misses the test that names it: {:?}",
        report_lines(&result)
    );
    let result = analysis(&[MACHINE_LOCK]);
    let mut want = smoke();
    want.insert(LOCK_TEST.to_owned(), Tier::Closure);
    assert_eq!(
        picks(&result),
        want,
        "machine_lock.py's own test or the smoke run is missing"
    );
    let result = analysis(&[PLACES]);
    let mut want = smoke();
    want.insert(HOLD_TEST.to_owned(), Tier::Closure);
    assert_eq!(
        picks(&result),
        want,
        "places.sh's own test (it names the path) is missing"
    );
}

#[test]
fn the_process_tools_crates_get_the_smoke_run_and_other_crates_none() {
    assert!(PROCESS_SCRIPTS.iter().all(|p| !p.ends_with('/')) && PROCESS_CRATES.iter().all(|c| c.ends_with('/')));
    let result = analysis(&["tools/rs/suites/src/app.rs"]);
    assert_eq!(
        picks(&result),
        smoke(),
        "a change to run_suites' crate gets no smoke run"
    );
    let result = analysis(&["tools/rs/common/src/lib.rs"]);
    assert!(
        result.picks.is_empty() && report_lines(&result)[0] == "no suites to run",
        "another crate's change runs suites"
    );
}

#[test]
fn a_smoke_suite_already_listed_keeps_its_own_tier_and_no_smoke_comes_without_a_process_script() {
    let result = analysis(&[HOLD, "studio/a/tests/small.luau"]);
    assert_eq!(
        picks(&result).get(SMALL),
        Some(&Tier::Direct),
        "a changed smoke suite is listed twice or as smoke"
    );
    let result = analysis(&[LEAF]);
    let lines = report_lines(&result);
    assert!(
        picks(&result) == BTreeMap::from([(BIG.to_owned(), Tier::Closure)]) && !lines[1].contains("smoke"),
        "a plain change gets a smoke run or a smoke count, or a suite that names land.sh reads what land.sh names: \
         {lines:?}"
    );
}

#[test]
fn the_dashboards_tests_are_suites_for_its_files() {
    let result = analysis(&[DASH_SERVER]);
    assert_eq!(
        picks(&result),
        BTreeMap::from([(DASH_TEST.to_owned(), Tier::Closure)]),
        "a dashboard module doesn't run the test that imports it"
    );
    let result = analysis(&[DASH_PAGE]);
    assert!(
        picks(&result) == BTreeMap::from([(DASH_TEST.to_owned(), Tier::Folder)]) && result.unread.is_empty(),
        "a dashboard file no suite is found to read doesn't run the dashboard's suites: {:?}",
        report_lines(&result)
    );
    let unread_py = format!("{DASH_TOOLS}/unread.py");
    let result = analysis(&[unread_py.as_str()]);
    assert!(
        result.unread.is_empty() && result.full.is_empty() && picks(&result).contains_key(DASH_TEST),
        "an unread dashboard module asks for the full suite"
    );
    let names: BTreeSet<String> = analysis(&[DASH_SERVER, LEAF])
        .picks
        .into_iter()
        .map(|p| p.name)
        .collect();
    assert_eq!(
        names,
        BTreeSet::from([DASH_TEST.to_owned(), BIG.to_owned()]),
        "a dashboard path changes the rest"
    );
}

/// The Seoul generator, which reads Kit: the dashboard names its process by this file's name.
const SEOUL_GENERATOR: &str = "studio/context/seoul_plan.py";

#[test]
fn on_the_real_tree_a_kit_or_seoul_change_selects_no_dashboard_suite() {
    let root = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let repo = Repo::open(Path::new(&root)).unwrap();
    let p = Patterns::new().unwrap();
    let suites = repo.suites(&p).unwrap();
    assert!(
        suites.iter().any(|(name, _)| is_dash_tool(name)),
        "discovery finds no dashboard suite"
    );
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, &repo.files);
    for changed in [KIT_ENTRY, SEOUL_GENERATOR] {
        let result = analyze(&tree, &p, &suites, &[changed.to_owned()], None);
        let dash: Vec<&str> = result
            .picks
            .iter()
            .chain(&result.wider)
            .filter(|pick| is_dash_tool(&pick.name))
            .map(|pick| pick.name.as_str())
            .collect();
        assert!(
            !result.picks.is_empty() && dash.is_empty(),
            "a change to {changed} selects the dashboard's suites (a name the dashboard matches reads as a path): \
             {dash:?}"
        );
    }
}
