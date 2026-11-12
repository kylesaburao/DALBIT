//! A suite that builds a Rust crate (its own script's `CRATE=` line, `whichsuites::crates`): a change to that crate, to
//! a crate it depends on, to a workspace-wide file or to a page its file-name glob matches selects it, and nothing else
//! does; under a hold that leaves it out, a changed crate it builds keeps the branch until the clear. On a fixture tree,
//! and on the real tree for the generators' suites that carry the line.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::PathBuf;

use whichsuites::analyze::{Analysis, Tier, analyze};
use whichsuites::closures::{Repo, closures};
use whichsuites::disk::Disk;
use whichsuites::hold::{self, Hold, VERDICT_LANDS, VERDICT_WAITS};
use whichsuites::holdreport::{apply_hold, held_builds, suite_reach};
use whichsuites::patterns::Patterns;
use whichsuites::py::json;
use whichsuites::py::path::normpath;
use whichsuites::tree::{Source, Tree};

const GEN_SUITE: &str = "context/tests/gen_check.sh";
const GEN_SCRIPT: &str = "studio/context/tests/gen_check.sh";
const PLAIN_SUITE: &str = "context/tests/plain.luau";
const PLAIN_SCRIPT: &str = "studio/context/tests/plain.luau";
const WORKSPACE: &str = "tools/rs/Cargo.toml";
const LOCK: &str = "tools/rs/Cargo.lock";
/// The workspace's check script: workspace-wide, but nothing is built from it.
const CHECK_SCRIPT: &str = "tools/rs/check.sh";
const GEN_SOURCE: &str = "tools/rs/gen/src/bin/gen.rs";
const DEP_SOURCE: &str = "tools/rs/core/src/lib.rs";
const DEV_ONLY_SOURCE: &str = "tools/rs/other/src/lib.rs";
const UNRELATED_SOURCE: &str = "tools/rs/lone/src/main.rs";
const INDEX_PAGE: &str = "studio/context/PlanGen.luau";
const NUMBERED_PAGE: &str = "studio/context/PlanGen12.luau";
const OTHER_PAGE: &str = "studio/context/PlanOther.luau";
const OTHER_MODULE: &str = "studio/context/Deploy.luau";

/// The generator crate's manifest: one build path dependency, one dev-only one.
const GEN_MANIFEST: &str = "[package]
name = \"gen-crate\"

[dependencies]
core-lib = { path = \"../core\" }
serde.workspace = true

[dev-dependencies]
other = { path = \"../other\" }
";

/// The suite's script: it names the crate it builds and its pages by a file-name glob.
const GEN_TEXT: &str = "#!/bin/sh
# Checks the generator's pages. Run from the repo root:
#     sh studio/context/tests/gen_check.sh
set -e
CRATE=gen-crate  # the crate it builds
PAGES=\"studio/context/PlanGen*.luau\"
ls $PAGES > /dev/null
cargo build -p \"$CRATE\"
";

fn files(gen_crate: &str) -> BTreeMap<String, String> {
    let gen_text = GEN_TEXT.replace("gen-crate  #", &format!("{gen_crate}  #"));
    [
        (
            WORKSPACE,
            "[workspace]\nmembers = [\"core\", \"gen\", \"other\", \"lone\"]\n".to_owned(),
        ),
        (LOCK, "version = 4\n".to_owned()),
        (CHECK_SCRIPT, "cargo test\n".to_owned()),
        (
            "tools/rs/core/Cargo.toml",
            "[package]\nname = \"core-lib\"\n".to_owned(),
        ),
        ("tools/rs/gen/Cargo.toml", GEN_MANIFEST.to_owned()),
        ("tools/rs/other/Cargo.toml", "[package]\nname = \"other\"\n".to_owned()),
        ("tools/rs/lone/Cargo.toml", "[package]\nname = \"lone\"\n".to_owned()),
        (GEN_SOURCE, "fn main() {}\n".to_owned()),
        (DEP_SOURCE, "pub fn one() {}\n".to_owned()),
        (DEV_ONLY_SOURCE, "pub fn two() {}\n".to_owned()),
        (UNRELATED_SOURCE, "fn main() {}\n".to_owned()),
        (INDEX_PAGE, "return {}\n".to_owned()),
        ("studio/context/PlanGen1.luau", "return {}\n".to_owned()),
        (NUMBERED_PAGE, "return {}\n".to_owned()),
        (OTHER_PAGE, "return {}\n".to_owned()),
        (OTHER_MODULE, "return {}\n".to_owned()),
        (GEN_SCRIPT, gen_text),
        (
            PLAIN_SCRIPT,
            "-- luau studio/context/tests/plain.luau\nprint(1)\n".to_owned(),
        ),
    ]
    .into_iter()
    .map(|(k, v)| (k.to_owned(), v))
    .collect()
}

fn suites() -> Vec<(String, String)> {
    vec![
        (GEN_SUITE.to_owned(), format!("sh {GEN_SCRIPT}")),
        (PLAIN_SUITE.to_owned(), format!("luau {PLAIN_SCRIPT}")),
    ]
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

struct Fixture {
    p: Patterns,
    source: Memory,
    paths: Vec<String>,
}

impl Fixture {
    fn new(gen_crate: &str) -> Self {
        let source = Memory(files(gen_crate));
        let paths = source.0.keys().cloned().collect();
        Self {
            p: Patterns::new().unwrap(),
            source,
            paths,
        }
    }

    fn analyze(&self, changed: &[&str]) -> Analysis {
        let tree = Tree::new(&self.source, &self.paths);
        let changed: Vec<String> = changed.iter().map(|c| (*c).to_owned()).collect();
        analyze(&tree, &self.p, &suites(), &changed, None)
    }

    fn picks(&self, changed: &[&str]) -> BTreeMap<String, Tier> {
        self.analyze(changed)
            .picks
            .iter()
            .map(|p| (p.name.clone(), p.tier))
            .collect()
    }
}

fn only_gen() -> BTreeMap<String, Tier> {
    BTreeMap::from([(GEN_SUITE.to_owned(), Tier::Closure)])
}

#[test]
fn a_change_in_the_generator_crate_selects_its_suite() {
    let f = Fixture::new("gen-crate");
    assert_eq!(f.picks(&[GEN_SOURCE]), only_gen());
    assert_eq!(
        f.picks(&["tools/rs/gen/Cargo.toml"]),
        only_gen(),
        "the crate's own manifest"
    );
}

#[test]
fn a_change_in_a_crate_it_depends_on_selects_it() {
    let f = Fixture::new("gen-crate");
    assert_eq!(f.picks(&[DEP_SOURCE]), only_gen());
    assert_eq!(f.picks(&[LOCK]), only_gen(), "a workspace-wide file");
    assert_eq!(f.picks(&[WORKSPACE]), only_gen(), "the workspace manifest");
}

#[test]
fn a_change_to_a_page_its_glob_matches_selects_it() {
    let f = Fixture::new("gen-crate");
    assert_eq!(f.picks(&[NUMBERED_PAGE]), only_gen());
    assert_eq!(
        f.picks(&[INDEX_PAGE]),
        only_gen(),
        "the glob's star matches nothing too"
    );
    for other in [OTHER_PAGE, OTHER_MODULE] {
        let result = f.analyze(&[other]);
        assert!(
            result.picks.is_empty() && result.unread == [other.to_owned()],
            "a file the glob doesn't match is read: {other}: {:?}",
            result.picks
        );
    }
}

#[test]
fn an_unrelated_change_selects_nothing() {
    let f = Fixture::new("gen-crate");
    for path in [DEV_ONLY_SOURCE, UNRELATED_SOURCE, CHECK_SCRIPT, "tools/rs/README.md"] {
        let result = f.analyze(&[path]);
        assert!(
            result.picks.is_empty() && result.unread.is_empty() && result.full.is_empty(),
            "{path} selects {:?}",
            result.picks
        );
    }
}

#[test]
fn a_crate_name_no_member_has_reads_every_rust_tool() {
    let f = Fixture::new("missing-crate");
    assert_eq!(f.picks(&[UNRELATED_SOURCE]), only_gen());
}

fn hold_of(suite: &str) -> Hold {
    let text = format!(
        "{{\"suites\": [\"{suite}\"], \"user\": \"someone\", \"where\": \"/w\", \"reason\": \"why\", \"since\": \"now\", \"regen\": null}}"
    );
    hold::parse_hold(&json::loads(&text).unwrap()).unwrap()
}

/// The verdict line under `held` for `changed`, with the left-out suites' changed builds as the blockers.
fn verdict(f: &Fixture, held: &Hold, changed: &[&str]) -> (Vec<String>, String) {
    let tree = Tree::new(&f.source, &f.paths);
    let list = suites();
    let names: Vec<String> = list.iter().map(|(n, _)| n.clone()).collect();
    let result = f.analyze(changed);
    let picked: Vec<String> = result.picks.iter().map(|p| p.name.clone()).collect();
    let reach = suite_reach(&tree, &f.p, &list, &hold::selected_by(&picked, &names));
    let out: BTreeSet<String> = hold::left_out(held, &picked, &names, &reach)
        .into_iter()
        .map(|(name, _)| name)
        .collect();
    let changed: BTreeSet<String> = changed.iter().map(|c| (*c).to_owned()).collect();
    let blockers = held_builds(&tree, &f.p, &list, &out, &changed);
    let (_, lines) = apply_hold(&result, held, &reach, &names, &blockers);
    (blockers, lines.last().cloned().unwrap_or_default())
}

#[test]
fn a_held_generator_keeps_a_change_to_its_crates_until_the_clear() {
    let f = Fixture::new("gen-crate");
    let held = hold_of(GEN_SUITE);
    let (blockers, last) = verdict(&f, &held, &[DEP_SOURCE]);
    assert!(
        blockers == [DEP_SOURCE.to_owned()] && last.starts_with(VERDICT_WAITS) && last.contains(DEP_SOURCE),
        "a held generator's crate lands beside the hold: {blockers:?} {last}"
    );
    let (blockers, last) = verdict(&f, &held, &[UNRELATED_SOURCE]);
    assert!(
        blockers.is_empty() && last == VERDICT_LANDS,
        "a Rust change outside the held suite waits: {blockers:?} {last}"
    );
    let (blockers, last) = verdict(&f, &hold_of(PLAIN_SUITE), &[DEP_SOURCE]);
    assert!(
        blockers.is_empty() && last == VERDICT_LANDS,
        "an unheld generator's crate waits: {blockers:?} {last}"
    );
}

/// Each real generator suite with the crate file a change to which must select it: its own crate's, and a dependency's.
const REAL_GENERATORS: [(&str, &str); 3] = [
    ("player/tests/hud_icons.sh", "tools/rs/hudicons/src/main.rs"),
    (
        "context/tests/seoul_towers_check.sh",
        "tools/rs/seoul-facades/src/lib.rs",
    ),
    ("context/tests/seoul_towers_check.sh", "tools/rs/seoul-core/src/lib.rs"),
];

/// A real crate no generator is built from.
const UNRELATED_REAL: &str = "tools/rs/mjob/src/main.rs";

#[test]
fn the_real_generator_suites_run_on_their_crates() {
    let root = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let repo = Repo::open(&root).unwrap();
    let p = Patterns::new().unwrap();
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, &repo.files);
    let list = repo.suites(&p).unwrap();
    for (suite, changed) in REAL_GENERATORS {
        let result = analyze(&tree, &p, &list, &[changed.to_owned()], None);
        let picks: Vec<(&str, Tier)> = result.picks.iter().map(|pk| (pk.name.as_str(), pk.tier)).collect();
        assert!(
            picks.contains(&(suite, Tier::Closure)),
            "{changed} doesn't select {suite}: {picks:?}"
        );
        let wanted: Vec<(String, String)> = list.iter().filter(|(name, _)| name == suite).cloned().collect();
        let owned = closures(&repo, &p, &wanted);
        assert!(
            owned.iter().all(|closure| closure.files.contains(changed)),
            "run_suites' cache key for {suite} misses {changed}, so a cached PASS replays after it changes"
        );
    }
    let result = analyze(&tree, &p, &list, &[UNRELATED_REAL.to_owned()], None);
    let generators: BTreeSet<&str> = REAL_GENERATORS.iter().map(|(suite, _)| *suite).collect();
    let picked: Vec<&str> = result
        .picks
        .iter()
        .map(|pk| pk.name.as_str())
        .filter(|name| generators.contains(name))
        .collect();
    assert!(
        picked.is_empty(),
        "{UNRELATED_REAL} selects {picked:?}: a manifest stopped parsing and the suites read all of tools/rs"
    );
}
