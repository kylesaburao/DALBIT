//! which_suites on a small fixture tree, each test named for the failure it catches, plus one read of the real
//! numerics README and manifest, of the real show data and of what selects the numerics' freshness check.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::PathBuf;

use whichsuites::analyze::{Analysis, Tier, analyze};
use whichsuites::buildread::NUMERICS_GENERATOR;
use whichsuites::consts::{BUNDLE_RUNNER, FULL_ONLY, FULL_SUITE_FILES, KIT_SOURCE_FILE, ONLY, RUN_LINE};
use whichsuites::consts::{NUMERICS_MANIFEST, NUMERICS_README, NUMERICS_SHOW_INPUTS};
use whichsuites::consts::{RUST_CHECK, RUST_TOOLS_PREFIX, SHOW_KIT_READER};
use whichsuites::disk::Disk;
use whichsuites::hold::{self, Hold, VERDICT_LANDS, VERDICT_WAITS, WAITS_FULL};
use whichsuites::holdreport::{
    SHOW_GENERATOR, apply_hold, hold_blockers, show_data_prefixes, suite_reach, unreadable_input,
};
use whichsuites::kitmap::{self, KitChange};
use whichsuites::numerics::read_numerics;
use whichsuites::patterns::Patterns;
use whichsuites::py::json;
use whichsuites::py::path::normpath;
use whichsuites::reads::Reader;
use whichsuites::report::{numerics_lines, report_lines, rust_lines};
use whichsuites::tree::{Source, Tree};

const KIT_PATH: &str = "studio/build/Kit.luau";
const KIT: &str = "-- the fixture's Kit
local Plan = require(script.Parent.Plan)
local Kit = {}
local SHARED = 4
local BASE = 5
local DOUBLED = BASE * 2

Kit.Alpha = {
\t-- a note on Alpha
\tValue = 1,
\tNested = {
\t\tDeep = 2,
\t},
}

Kit.Beta = {
\tOther = 3,
}

Kit.Gamma = {
\tFromShared = SHARED,
}

Kit.Delta = {
\tFromAlpha = Kit.Alpha.Value,
}

Kit.Epsilon = {
\tDoubled = DOUBLED,
\tList = {
\t\t7,
\t\t8,
\t},
}

Kit.Zeta = {
\tTwice = Kit.Delta.FromAlpha * 2,
}

do
\tKit.Eta = table.freeze({
\t\tInDo = 9,
\t})
end

function Kit.helper(x)
\treturn x
end

return Kit
";
const BUNDLE: &str = "python3 studio/gates/luau_bundle.py ";
const READS_ALPHA: &str = "studio/a/tests/reads_alpha.luau";
const READS_BETA: &str = "studio/a/tests/reads_beta.luau";
const READS_GAMMA: &str = "studio/a/tests/reads_gamma.luau";
const READS_DELTA: &str = "studio/a/tests/reads_delta.luau";
const READS_DEEP: &str = "studio/a/tests/reads_deep.luau";
const READS_DOUBLED: &str = "studio/a/tests/reads_doubled.luau";
const READS_EPSILON_BLOCK: &str = "studio/a/tests/reads_epsilon_block.luau";
const READS_TWICE: &str = "studio/a/tests/reads_twice.luau";
const READS_IN_DO: &str = "studio/a/tests/reads_in_do.luau";
const READS_ETA_BLOCK: &str = "studio/a/tests/reads_eta_block.luau";
const NAMES_NOTHING: &str = "studio/a/tests/names_nothing.luau";
const TRANSITIVE: &str = "studio/b/tests/transitive.luau";
const NO_KIT: &str = "studio/c/tests/no_kit.luau";
const GLOB_DRIVER: &str = "studio/d/tests/globs.py";
const USES_FIXTURE: &str = "studio/g/tests/uses_fixture.luau";
const FIXTURE: &str = "studio/g/tests/fixtures/shape.luau";
const NAMES_RUST: &str = "studio/h/tests/names_rust.py";
const LEAF: &str = "studio/b/Leaf.luau";
const UNREAD: &str = "studio/f/Unread.luau";
const DOCS_TOOL_READ: &str = "docs/x/tools/read_by_a_suite.py";
const DOCS_TOOL_UNREAD: &str = "docs/x/tools/read_by_none.py";
/// Data and code outside docs/ that no suite reads, a data file a suite names in its script, and that suite.
const DATA_UNREAD: &str = "tools/m/ids.json";
const CODE_UNREAD: &str = "tools/m/gen.py";
const DATA_READ: &str = "tools/m/table.csv";
const DATA_SUITE: &str = "i/tests/reads_data.py";
/// Runs b/tests/transitive.luau's script: it reaches that suite.
const WRAPS: &str = "studio/i/tests/wraps.luau";
const WRAPS_NAME: &str = "i/tests/wraps.luau";
const HELD: &str = "b/tests/transitive.luau";

fn rust_manifest() -> String {
    format!("{RUST_TOOLS_PREFIX}Cargo.toml")
}

fn rust_source() -> String {
    format!("{RUST_TOOLS_PREFIX}common/src/lib.rs")
}

fn rust_diff() -> Vec<String> {
    vec![rust_manifest(), RUST_CHECK.to_owned(), rust_source()]
}

fn files() -> BTreeMap<String, String> {
    let mut f: BTreeMap<String, String> = [
        (KIT_PATH, KIT),
        ("studio/build/Plan.luau", "return {}\n"),
        ("studio/gates/luau_bundle.py", "# the fixture's runner\n"),
        (READS_ALPHA, "local Kit = ...\nprint(Kit.Alpha.Value)\n"),
        (READS_BETA, "local Kit = ...\nprint(Kit.Beta.Other)\n"),
        (READS_GAMMA, "local Kit = ...\nprint(Kit.Gamma.FromShared)\n"),
        (READS_DELTA, "local Kit = ...\nprint(Kit.Delta.FromAlpha)\n"),
        (READS_DEEP, "local Kit = ...\nprint(Kit.Alpha.Nested.Deep)\n"),
        (READS_DOUBLED, "local Kit = ...\nprint(Kit.Epsilon.Doubled)\n"),
        (
            READS_EPSILON_BLOCK,
            "local Kit = ...\nfor _, v in Kit.Epsilon do print(v) end\n",
        ),
        (READS_TWICE, "local Kit = ...\nprint(Kit.Zeta.Twice)\n"),
        (READS_IN_DO, "local Kit = ...\nprint(Kit.Eta.InDo)\n"),
        (
            READS_ETA_BLOCK,
            "local Kit = ...\nfor _, v in Kit.Eta do print(v) end\n",
        ),
        (NAMES_NOTHING, "local Kit = ...\nprint(Kit)\n"),
        (TRANSITIVE, "local Mid = require(\"../Mid\")\nprint(Mid)\n"),
        ("studio/b/Mid.luau", "return require(script.Parent.Leaf)\n"),
        (LEAF, "return 1\n"),
        (NO_KIT, "print(1)\n"),
        (
            GLOB_DRIVER,
            "import glob\nimport os\nPATHS = glob.glob(os.path.join(\"studio\", \"e\", \"*.luau\"))\n",
        ),
        ("studio/e/Built.luau", "return 2\n"),
        (UNREAD, "return 3\n"),
        (DOCS_TOOL_READ, "print(1)\n"),
        (DOCS_TOOL_UNREAD, "print(2)\n"),
        (DATA_UNREAD, "{}\n"),
        (CODE_UNREAD, "print(3)\n"),
        (DATA_READ, "a,b\n"),
        (DATA_SUITE, "rows = open(\"tools/m/table.csv\")\n"),
        (
            USES_FIXTURE,
            "local Shape = require(\"./fixtures/shape\")\nprint(Shape)\n",
        ),
        (FIXTURE, "return 4\n"),
        (
            WRAPS,
            "local Transitive = require(\"../../b/tests/transitive\")\nprint(Transitive)\n",
        ),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_owned(), v.to_owned()))
    .collect();
    f.insert(
        NAMES_RUST.to_owned(),
        format!("CHECK = \"{RUST_CHECK}\"\nTOOLS = \"{RUST_TOOLS_PREFIX}\"\n"),
    );
    f.insert(rust_manifest(), "[workspace]\n".to_owned());
    f.insert(RUST_CHECK.to_owned(), "cargo test\n".to_owned());
    f.insert(rust_source(), "pub fn one() {}\n".to_owned());
    f
}

fn suites() -> Vec<(String, String)> {
    let mut out: Vec<(String, String)> = [
        ("a/tests/reads_alpha.luau", READS_ALPHA),
        ("a/tests/reads_beta.luau", READS_BETA),
        ("a/tests/reads_gamma.luau", READS_GAMMA),
        ("a/tests/reads_delta.luau", READS_DELTA),
        ("a/tests/reads_deep.luau", READS_DEEP),
        ("a/tests/reads_doubled.luau", READS_DOUBLED),
        ("a/tests/reads_epsilon_block.luau", READS_EPSILON_BLOCK),
        ("a/tests/reads_twice.luau", READS_TWICE),
        ("a/tests/reads_in_do.luau", READS_IN_DO),
        ("a/tests/reads_eta_block.luau", READS_ETA_BLOCK),
        ("a/tests/names_nothing.luau", NAMES_NOTHING),
    ]
    .into_iter()
    .map(|(name, path)| (name.to_owned(), format!("{BUNDLE}{path} kit")))
    .collect();
    out.push(("b/tests/transitive.luau".to_owned(), format!("luau {TRANSITIVE}")));
    out.push(("c/tests/no_kit.luau".to_owned(), format!("luau {NO_KIT}")));
    out.push(("d/tests/globs.py".to_owned(), format!("python3 {GLOB_DRIVER}")));
    out.push(("g/tests/uses_fixture.luau".to_owned(), format!("luau {USES_FIXTURE}")));
    out.push(("h/tests/names_rust.py".to_owned(), format!("python3 {NAMES_RUST}")));
    out
}

fn kit_takers() -> BTreeSet<String> {
    suites()
        .into_iter()
        .filter(|(_, cmd)| cmd.ends_with(" kit"))
        .map(|(n, _)| n)
        .collect()
}

/// The fixture's files in memory: a file's text, and its path unchanged (the fixture has no links).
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

struct Fixture {
    p: Patterns,
    source: Memory,
    paths: Vec<String>,
}

impl Fixture {
    fn new() -> Self {
        let source = Memory(files());
        let paths = source.0.keys().cloned().collect();
        Self {
            p: Patterns::new().unwrap(),
            source,
            paths,
        }
    }

    fn analyze_with(&self, suite_list: &[(String, String)], changed: &[&str], change: Option<&KitChange>) -> Analysis {
        let tree = Tree::new(&self.source, &self.paths);
        let changed: Vec<String> = changed.iter().map(|c| (*c).to_owned()).collect();
        analyze(&tree, &self.p, suite_list, &changed, change)
    }

    /// ({name: tier}, the analysis) (`picks`).
    fn picks(&self, changed: &[&str], change: Option<&KitChange>) -> (BTreeMap<String, Tier>, Analysis) {
        let result = self.analyze_with(&suites(), changed, change);
        (result.picks.iter().map(|p| (p.name.clone(), p.tier)).collect(), result)
    }

    /// The fixture Kit's 1-based line that holds needle (`line_of`).
    fn line_of(needle: &str) -> usize {
        KIT.split('\n').position(|l| l.contains(needle)).unwrap() + 1
    }

    fn change_at(&self, needles: &[&str]) -> KitChange {
        let ranges: Vec<(usize, usize)> = needles.iter().map(|n| (Self::line_of(n), 1)).collect();
        kitmap::kit_change(&self.p, KIT, &ranges)
    }

    /// The old side at old_needle and the new side at new_needle (None: a deletion there) (`old_new`).
    fn old_new(&self, old_needle: &str, new_needle: Option<&str>) -> KitChange {
        let new_range = match new_needle {
            Some(needle) => (Self::line_of(needle), 1),
            None => (Self::line_of(old_needle), 0),
        };
        kitmap::merge(
            &kitmap::kit_change(&self.p, KIT, &[(Self::line_of(old_needle), 1)]),
            &kitmap::kit_change(&self.p, KIT, &[new_range]),
        )
    }
}

fn wider_names(result: &Analysis) -> BTreeSet<String> {
    result.wider.iter().map(|p| p.name.clone()).collect()
}

fn has(got: &BTreeMap<String, Tier>, name: &str) -> bool {
    got.contains_key(name)
}

/// The real repo's root.
fn repo() -> String {
    let repo = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    std::fs::canonicalize(repo).unwrap().to_string_lossy().into_owned()
}

#[test]
fn the_numerics_reminder_prints_the_readmes_fenced_commands() {
    let repo = repo();
    let p = Patterns::new().unwrap();
    let disk = Disk::new(&repo);
    let tree = Tree::new(&disk, &[]);
    let list = std::fs::read_to_string(format!("{repo}/{NUMERICS_SHOW_INPUTS}")).unwrap();
    let an_input = list
        .lines()
        .find(|line| !line.is_empty() && !line.starts_with('#'))
        .unwrap()
        .to_owned();
    let readme = std::fs::read_to_string(format!("{repo}/{NUMERICS_README}")).unwrap();
    let documented: Vec<&str> = readme
        .split("```")
        .skip(1)
        .step_by(2)
        .flat_map(|block| block.split('\n'))
        .filter(|line| line.starts_with("tools/rs/bin/numerics "))
        .collect();
    let inputs = read_numerics(&tree, &p).unwrap();
    let printed: Vec<String> = numerics_lines(&inputs, &BTreeSet::from([an_input]))
        .into_iter()
        .skip(1)
        .map(|l| l.trim().to_owned())
        .collect();
    assert!(
        !documented.is_empty() && printed == documented,
        "{printed:?} vs {documented:?}"
    );
}

#[test]
fn kit_hunks_list_readers_by_field() {
    let f = Fixture::new();
    let (got, result) = f.picks(&[KIT_PATH], Some(&f.change_at(&["Other = 3"])));
    assert_eq!(
        got.get("a/tests/reads_beta.luau"),
        Some(&Tier::Kit),
        "a change to one block runs every Kit reader"
    );
    assert!(
        !has(&got, "a/tests/reads_alpha.luau") && !has(&got, "a/tests/reads_gamma.luau"),
        "suggests everything"
    );
    assert!(
        !has(&got, "c/tests/no_kit.luau"),
        "a suite that takes no Kit is listed for a Kit hunk"
    );
    assert!(
        !has(&got, "a/tests/names_nothing.luau") && wider_names(&result).contains("a/tests/names_nothing.luau"),
        "a suite passing Kit whole is lost"
    );
}

#[test]
fn an_unattributable_hunk_lists_every_kit_taker() {
    let f = Fixture::new();
    let change = f.change_at(&["return Kit"]);
    let (got, _) = f.picks(&[KIT_PATH], Some(&change));
    let names: BTreeSet<String> = got.keys().cloned().collect();
    assert!(
        change.every && kit_takers().is_subset(&names) && !has(&got, "c/tests/no_kit.luau"),
        "{got:?}"
    );
    let (got, _) = f.picks(&[KIT_PATH], None);
    let names: BTreeSet<String> = got.keys().cloned().collect();
    assert!(
        kit_takers().is_subset(&names),
        "a Kit file with no line ranges (--files) lists too few: {got:?}"
    );
}

#[test]
fn locals_and_derived_keys_reach_their_readers() {
    let f = Fixture::new();
    let (got, _) = f.picks(&[KIT_PATH], Some(&f.change_at(&["local SHARED"])));
    assert!(
        has(&got, "a/tests/reads_gamma.luau") && !has(&got, "a/tests/reads_beta.luau"),
        "{got:?}"
    );
    let (got, _) = f.picks(&[KIT_PATH], Some(&f.change_at(&["Value = 1"])));
    assert!(
        has(&got, "a/tests/reads_delta.luau") && has(&got, "a/tests/reads_alpha.luau"),
        "{got:?}"
    );
    assert!(
        has(&got, "a/tests/reads_twice.luau") && !has(&got, "a/tests/reads_beta.luau"),
        "a computed field's reader is left out: {got:?}"
    );
    let (got, _) = f.picks(&[KIT_PATH], Some(&f.change_at(&["local BASE"])));
    assert!(
        has(&got, "a/tests/reads_doubled.luau")
            && !has(&got, "a/tests/reads_epsilon_block.luau")
            && !has(&got, "a/tests/reads_beta.luau"),
        "a value set by a local loses its reader: {got:?}"
    );
}

#[test]
fn a_key_edit_narrows_with_a_wider_line() {
    let f = Fixture::new();
    let (got, result) = f.picks(&[KIT_PATH], Some(&f.change_at(&["Deep = 2"])));
    let wider = wider_names(&result);
    assert!(
        !wider.contains("a/tests/reads_delta.luau"),
        "one field reaches every block: {wider:?}"
    );
    assert!(
        has(&got, "a/tests/reads_deep.luau")
            && !has(&got, "a/tests/reads_alpha.luau")
            && wider.contains("a/tests/reads_alpha.luau"),
        "a one-field edit suggests the whole block: {got:?}"
    );
    let lines = report_lines(&result);
    assert!(
        lines[0].ends_with(&format!("{ONLY} a/tests/reads_deep.luau")),
        "{lines:?}"
    );
    assert!(lines[1].starts_with(&format!(
        "wider, if the field is read generically: {} suites: ",
        result.wider.len()
    )));
    assert!(
        lines[1].contains(&format!("{ONLY} a/tests/reads_alpha.luau")),
        "{lines:?}"
    );
}

#[test]
fn a_key_in_a_do_table_is_attributed() {
    let f = Fixture::new();
    let (got, result) = f.picks(&[KIT_PATH], Some(&f.change_at(&["InDo = 9"])));
    assert!(
        has(&got, "a/tests/reads_in_do.luau")
            && !has(&got, "a/tests/reads_eta_block.luau")
            && wider_names(&result).contains("a/tests/reads_eta_block.luau"),
        "a Kit table inside `do` never narrows: {got:?}"
    );
}

#[test]
fn unattributable_lines_fall_back_to_the_block_set() {
    let f = Fixture::new();
    let epsilon = KitChange {
        blocks: BTreeSet::from(["Epsilon".to_owned()]),
        every: false,
        ..KitChange::every()
    };
    let (block_set, _) = f.picks(&[KIT_PATH], Some(&epsilon));
    let (got, result) = f.picks(&[KIT_PATH], Some(&f.old_new("\t\t7,", Some("\t\t8,"))));
    assert!(
        got == block_set && has(&got, "a/tests/reads_epsilon_block.luau") && result.wider.is_empty(),
        "a read of the list is missed: {got:?}"
    );
    let body = f.change_at(&["return x"]);
    let (_, result) = f.picks(&[KIT_PATH], Some(&body));
    assert!(
        !kitmap::narrows(&body) && result.wider.is_empty(),
        "the function's callers are missed"
    );
    let renamed = f.old_new("Kit.Beta = {", Some("Kit.Gamma = {"));
    assert!(
        !kitmap::narrows(&renamed),
        "a renamed block's old readers are missed: {renamed:?}"
    );
}

#[test]
fn comment_only_hunks_keep_their_block() {
    let f = Fixture::new();
    let (got, result) = f.picks(&[KIT_PATH], Some(&f.change_at(&["a note on Alpha"])));
    assert!(
        has(&got, "a/tests/reads_alpha.luau") && !has(&got, "a/tests/reads_beta.luau") && result.wider.is_empty(),
        "a comment edit changes what's suggested: {got:?}"
    );
    let mixed = f.change_at(&["a note on Alpha", "Other = 3"]);
    let (got, _) = f.picks(&[KIT_PATH], Some(&mixed));
    assert!(
        kitmap::narrows(&mixed)
            && has(&got, "a/tests/reads_alpha.luau")
            && has(&got, "a/tests/reads_beta.luau")
            && !has(&got, "a/tests/reads_gamma.luau"),
        "a comment hunk beside a key's hunk loses its treatment: {got:?}"
    );
    let deleted = f.old_new("Other = 3", None);
    assert!(
        kitmap::narrows(&deleted) && deleted.fields == BTreeSet::from(["Other".to_owned()]),
        "the line beside a deleted key forces a fallback: {deleted:?}"
    );
}

#[test]
fn reads_are_found_at_their_tiers() {
    let f = Fixture::new();
    let (got, _) = f.picks(&[LEAF], None);
    assert_eq!(
        got,
        BTreeMap::from([("b/tests/transitive.luau".to_owned(), Tier::Closure)]),
        "a shared module's reader"
    );
    let (got, _) = f.picks(&[TRANSITIVE], None);
    assert_eq!(
        got.get("b/tests/transitive.luau"),
        Some(&Tier::Direct),
        "a suite's own test file is direct"
    );
    let (got, _) = f.picks(&["studio/e/Built.luau"], None);
    assert_eq!(
        got,
        BTreeMap::from([("d/tests/globs.py".to_owned(), Tier::Closure)]),
        "a file-name glob's match is left out"
    );
    let (got, _) = f.picks(&[USES_FIXTURE, FIXTURE], None);
    assert!(
        got == BTreeMap::from([("g/tests/uses_fixture.luau".to_owned(), Tier::Direct)]),
        "a fixture edit falls back to the full suite: {got:?}"
    );
    let (got, _) = f.picks(&[FIXTURE], None);
    assert!(
        got == BTreeMap::from([("g/tests/uses_fixture.luau".to_owned(), Tier::Closure)]),
        "a fixture alone loses its suite: {got:?}"
    );
}

#[test]
fn full_suite_answers_list_no_suite() {
    let f = Fixture::new();
    let (_, result) = f.picks(&["studio/gates/luau_bundle.py"], None);
    let lines = report_lines(&result);
    assert!(
        lines[0] == RUN_LINE && lines[1].contains("run the full suite"),
        "{lines:?}"
    );
    let (_, result) = f.picks(&[KIT_SOURCE_FILE], None);
    let lines = report_lines(&result);
    assert!(
        lines[0] == RUN_LINE && lines[1].contains("run the full suite") && lines[1].contains(KIT_SOURCE_FILE),
        "{lines:?}"
    );
    assert!(
        lines[2] == FULL_ONLY && !lines.iter().any(|l| l.contains(ONLY) || l.starts_with("  ")),
        "a list runs before the full run: {lines:?}"
    );
    let (_, result) = f.picks(&["docs/notes.md"], None);
    assert!(
        report_lines(&result)[0] != RUN_LINE,
        "every doc edit asks for the full suite"
    );
}

#[test]
fn the_run_line_and_its_extras() {
    let f = Fixture::new();
    let (_, result) = f.picks(&[LEAF], None);
    assert_eq!(
        report_lines(&result)[0],
        format!("{RUN_LINE} --only b/tests/transitive.luau")
    );
    let mut wrapped = suites();
    wrapped.push(("x/b/tests/transitive.luau".to_owned(), format!("luau {NO_KIT}")));
    let result = f.analyze_with(&wrapped, &[LEAF], None);
    assert_eq!(
        result.extras,
        ["x/b/tests/transitive.luau"],
        "the run picks up an extra silently"
    );
}

#[test]
fn rust_tools_are_checked_by_the_rust_check_alone() {
    let f = Fixture::new();
    let diff = rust_diff();
    let refs: Vec<&str> = diff.iter().map(String::as_str).collect();
    let (got, result) = f.picks(&refs, None);
    let lines = report_lines(&result);
    assert!(
        got.is_empty() && result.full.is_empty() && lines[0] == "no suites to run",
        "a Rust change runs the Python suites: {lines:?}"
    );
    let reminders = rust_lines(&diff.iter().cloned().collect());
    assert!(
        reminders.len() == 1 && reminders[0].starts_with(&format!("reminder, not run: {RUST_CHECK} ")),
        "a Rust change goes unchecked: {reminders:?}"
    );
    let mut mixed = refs.clone();
    mixed.push(LEAF);
    let (got, result) = f.picks(&mixed, None);
    let (leaf_got, leaf_result) = f.picks(&[LEAF], None);
    assert!(
        got == leaf_got && report_lines(&result) == report_lines(&leaf_result),
        "tools/rs paths change the rest"
    );
    let mut mixed = refs.clone();
    mixed.push(UNREAD);
    let (_, result) = f.picks(&mixed, None);
    let lines = report_lines(&result);
    assert!(
        result.full.is_empty() && lines[0] != RUN_LINE,
        "a path no suite reads asks for no full run: {lines:?}"
    );
    assert!(
        rust_lines(&BTreeSet::from([LEAF.to_owned()])).is_empty(),
        "a diff with no tools/rs path gets a reminder"
    );
}

fn held() -> Hold {
    let text = format!(
        "{{\"suites\": [\"{HELD}\"], \"user\": \"someone\", \"where\": \"/w\", \"reason\": \"why\", \"since\": \"now\", \"regen\": null}}"
    );
    hold::parse_hold(&json::loads(&text).unwrap()).unwrap()
}

fn hold_suites() -> Vec<(String, String)> {
    let mut list = suites();
    list.push((WRAPS_NAME.to_owned(), format!("luau {WRAPS}")));
    list
}

#[test]
fn the_hold_leaves_out_held_and_reaching_suites() {
    let f = Fixture::new();
    let list = hold_suites();
    let names: Vec<String> = list.iter().map(|(n, _)| n.clone()).collect();
    let tree = Tree::new(&f.source, &f.paths);
    let result = f.analyze_with(&list, &[LEAF, NO_KIT], None);
    let picked: Vec<String> = result.picks.iter().map(|p| p.name.clone()).collect();
    let reach = suite_reach(&tree, &f.p, &list, &hold::selected_by(&picked, &names));
    assert!(
        reach.get(WRAPS_NAME) == Some(&BTreeSet::from([HELD.to_owned()]))
            && reach.get("c/tests/no_kit.luau") == Some(&BTreeSet::new()),
        "a held suite starts through a closure: {reach:?}"
    );
    let held = held();
    let (kept, lines) = apply_hold(&result, &held, &reach, &names, &[]);
    assert_eq!(
        report_lines(&kept)[0],
        format!("{RUN_LINE} {ONLY} c/tests/no_kit.luau"),
        "the run line keeps a held suite"
    );
    let left: Vec<&String> = lines.iter().filter(|l| l.starts_with(hold::LEFT_OUT)).collect();
    assert!(
        left.len() == 2
            && left.iter().any(|l| l.contains(&format!("{HELD} is held")))
            && left
                .iter()
                .any(|l| l.contains(&format!("{WRAPS_NAME} reaches held {HELD}"))),
        "a left-out suite says nothing of why: {left:?}"
    );
    assert_eq!(
        lines[lines.len() - 2..],
        [held.line(), VERDICT_LANDS.to_owned()],
        "the hold's line and verdict"
    );
    let (_, lines) = apply_hold(&result, &held, &reach, &names, &[KIT_PATH.to_owned()]);
    let last = lines.last().unwrap();
    assert!(
        last.starts_with(VERDICT_WAITS) && last.contains(KIT_PATH),
        "a Kit path lands beside the hold: {last}"
    );
    let full = f.analyze_with(&list, &[BUNDLE_RUNNER], None);
    let (_, lines) = apply_hold(&full, &held, &BTreeMap::new(), &names, &[]);
    assert_eq!(
        lines.last().unwrap(),
        &format!("{VERDICT_WAITS}{WAITS_FULL}"),
        "land.sh starts a refused full run"
    );
}

#[test]
fn hold_blockers_name_blocked_paths_and_unreadable_inputs() {
    let f = Fixture::new();
    let tree = Tree::new(&f.source, &f.paths);
    let blocked = hold_blockers(
        &tree,
        &f.p,
        &BTreeSet::from(["studio/context/x.py".to_owned(), LEAF.to_owned()]),
    )
    .unwrap();
    assert!(
        blocked.contains(&"studio/context/x.py".to_owned()) && !blocked.contains(&LEAF.to_owned()),
        "{blocked:?}"
    );
    let blockers = hold_blockers(&tree, &f.p, &BTreeSet::from([LEAF.to_owned()])).unwrap();
    assert_eq!(
        blockers,
        [unreadable_input(NUMERICS_MANIFEST), unreadable_input(SHOW_GENERATOR)],
        "a missing manifest lets anything land"
    );
}

#[test]
fn the_real_show_data_is_show_data() {
    let repo = repo();
    let git = whichsuites::git::Git::new(std::path::Path::new(&repo));
    let listed = git
        .checked(&["ls-files", "--cached", "--others", "--exclude-standard"])
        .unwrap();
    let files: Vec<String> = listed.lines().map(str::to_owned).collect();
    let disk = Disk::new(&repo);
    let tree = Tree::new(&disk, &files);
    let prefixes = show_data_prefixes(&tree, &Patterns::new().unwrap()).unwrap();
    assert!(
        prefixes.contains(&"studio/club/client/PreparedNumerics/".to_owned())
            && prefixes.contains(&NUMERICS_MANIFEST.to_owned()),
        "show data lands during a hold: {prefixes:?}"
    );
}

#[test]
fn a_sys_path_entry_is_not_a_folder_read() {
    let files: BTreeMap<String, String> = [
        (
            "studio/x/tool.py",
            "import os\nimport sys\nsys.path.insert(0, os.path.join(REPO, \"studio\", \"lib\"))\n\
             sys.path.append(\"studio/lib2\")\nimport helper\n",
        ),
        (
            "studio/x/data.py",
            "import os\nDATA = os.path.join(REPO, \"studio\", \"lib\")\n",
        ),
        ("studio/lib/helper.py", "X = 1\n"),
        ("studio/lib/other.json", "{}\n"),
        ("studio/lib2/more.py", "Y = 2\n"),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_owned(), v.to_owned()))
    .collect();
    let source = Memory(files);
    let paths: Vec<String> = source.0.keys().cloned().collect();
    let tree = Tree::new(&source, &paths);
    let p = Patterns::new().unwrap();
    let mut reader = Reader::new(&tree, &p);
    let tool = reader.reads("studio/x/tool.py");
    assert!(
        tool.folders.is_empty(),
        "a sys.path entry reads every file in its folder: {:?}",
        tool.folders
    );
    assert!(
        tool.files.contains("studio/lib/helper.py"),
        "a module imported from a sys.path entry is lost: {:?}",
        tool.files
    );
    let data = reader.reads("studio/x/data.py");
    assert!(
        data.folders.contains(&("studio/lib".to_owned(), false)),
        "a join outside sys.path stops counting as a folder read: {:?}",
        data.folders
    );
}

#[test]
fn a_file_no_suite_reads_selects_nothing_whatever_it_is() {
    let f = Fixture::new();
    let (got, result) = f.picks(&[DOCS_TOOL_UNREAD], None);
    let lines = report_lines(&result);
    assert!(
        got.is_empty() && result.full.is_empty() && lines[0] == "no suites to run",
        "an unread docs tool selects nothing: {lines:?}"
    );
    for path in [UNREAD, DATA_UNREAD, CODE_UNREAD] {
        let (got, result) = f.picks(&[path], None);
        let lines = report_lines(&result);
        assert!(
            got.is_empty() && result.full.is_empty() && lines[0] == "no suites to run",
            "{path} no suite reads selects nothing, not the full suite: {lines:?}"
        );
    }
    let mut list = suites();
    list.push((
        "i/tests/reads_docs_tool.py".to_owned(),
        format!("python3 {DOCS_TOOL_READ}"),
    ));
    let result = f.analyze_with(&list, &[DOCS_TOOL_READ], None);
    let names: Vec<&str> = result.picks.iter().map(|p| p.name.as_str()).collect();
    assert!(
        names == ["i/tests/reads_docs_tool.py"],
        "a docs tool a suite reads selects that suite: {names:?}"
    );
}

#[test]
fn a_data_file_a_suite_reads_still_selects_that_suite() {
    let f = Fixture::new();
    let mut list = suites();
    list.push((DATA_SUITE.to_owned(), format!("python3 {DATA_SUITE}")));
    let result = f.analyze_with(&list, &[DATA_READ], None);
    let names: Vec<&str> = result.picks.iter().map(|p| p.name.as_str()).collect();
    assert_eq!(names, [DATA_SUITE], "the suite that names the file is picked");
}

#[test]
fn only_the_shared_runners_ask_for_the_full_suite() {
    let f = Fixture::new();
    for path in FULL_SUITE_FILES {
        let (_, result) = f.picks(&[path], None);
        assert_eq!(result.full, [path], "{path}");
        assert_eq!(report_lines(&result)[0], RUN_LINE, "{path}");
    }
    assert!(
        FULL_SUITE_FILES.contains(&BUNDLE_RUNNER),
        "the bundle runner is one of them"
    );
}

/// On the real tree, the numerics generator and each show input select the scene numerics' freshness check
/// (SHOW_KIT_READER) by its own script: its `CRATE=` line reads the numerics crate, and it names each show input.
/// Catches a generator move or a show input the check no longer reads.
#[test]
fn the_numerics_generator_and_the_show_inputs_select_prepared_freshness() {
    let repo = repo();
    let git = whichsuites::git::Git::new(std::path::Path::new(&repo));
    let listed = git
        .checked(&["ls-files", "--cached", "--others", "--exclude-standard"])
        .unwrap();
    let files: Vec<String> = listed.lines().map(str::to_owned).collect();
    let disk = Disk::new(&repo);
    let tree = Tree::new(&disk, &files);
    let p = Patterns::new().unwrap();
    let script = whichsuites::discover::suite_script(SHOW_KIT_READER);
    let cmd = format!("sh {script}");
    assert_eq!(whichsuites::discover::suite_name(&p, &cmd), SHOW_KIT_READER);
    let suite_list = [(SHOW_KIT_READER.to_owned(), cmd)];
    let (inputs, _) = read_numerics(&tree, &p).unwrap().unwrap();
    assert!(!inputs.is_empty(), "no show inputs read");
    for changed in std::iter::once(NUMERICS_GENERATOR.to_owned()).chain(inputs) {
        let result = analyze(&tree, &p, &suite_list, std::slice::from_ref(&changed), None);
        assert!(
            result.picks.iter().any(|pick| pick.name == SHOW_KIT_READER),
            "{changed} leaves out {SHOW_KIT_READER}"
        );
    }
}
