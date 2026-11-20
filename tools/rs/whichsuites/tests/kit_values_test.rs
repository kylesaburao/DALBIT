//! A Kit change decided by Kit's evaluated values (src/kitvalues), on a scratch repo whose Kit has two sections and a
//! function, each read by its own suite, and one suite that iterates Kit:
//! - moving both sections into sibling modules with every value and the function's code the same selects no suite
//!   (it catches a move read as a change of every line, or a function compared by where it sits);
//! - a value change in one sibling selects only that section's reader, and the reader that iterates Kit only on the
//!   wider line (it catches a sibling's change reaching every Kit reader, or a field's name picking a suite that
//!   names no block whose values differ);
//! - a function's code change selects its reader (it catches functions compared as equal by their value alone);
//! - a change in a table two blocks share selects both blocks' readers (it catches a table compared only where the dump
//!   met it first);
//! - the mesh catalogue's generator and ids, which no suite reads, select nothing.
//!
//! It needs `luau` on PATH, as the suites do.
//!
//! Run: cargo test -p whichsuites --test kit_values_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use whichsuites::consts::{KIT_ENTRY, KIT_MODULES, KIT_STUBS_HOST, ONLY, PLAN_FILE};
use whichsuites::run::{EXIT_OK, Place, main_with};

const HOLD_FILE: &str = "no-hold.json";
/// The stubs' host: only its stub block is read.
const STUBS_HOST: &str =
    "-- the fixture's stubs\n-- BEGIN STUBS\nscript = { Parent = { Plan = \"./Plan\" } }\n-- END STUBS\n";
/// Kit with both sections and the function in the entry module.
const KIT_WHOLE: &str = "local Plan = require(script.Parent.Plan)
local Kit = {}
Kit.Food = {
\tHeat = 3,
\tName = \"grill\",
}
Kit.Celeb = {
\tCount = Plan.N,
}
function Kit.twice(n)
\treturn n * 2
end
return Kit
";
/// The suites: each reads Kit and names what it reads; the last names a Food field's name on another table only.
const SUITES: [(&str, &str); 5] = [
    ("studio/food/tests/reads_food.luau", "print(Kit.Food.Heat)"),
    ("studio/celeb/tests/reads_celeb.luau", "print(Kit.Celeb.Count)"),
    ("studio/fn/tests/calls_twice.luau", "print(Kit.twice(2))"),
    ("studio/all/tests/iterates.luau", "for k in Kit do print(Kit[k]) end"),
    (
        "studio/lamp/tests/names_heat.luau",
        "local lamp = { Heat = 1 }\nprint(lamp.Heat, Kit.Celeb)",
    ),
];
/// A Kit whose Bar holds Food's Grill table, met first under Food.
const KIT_SHARED: &str = "local Plan = require(script.Parent.Plan)
local Kit = {}
Kit.Food = {
\tGrill = {
\t\tSize = 1,
\t},
}
Kit.Bar = {
\tGrill = Kit.Food.Grill,
}
return Kit
";
/// The suite that reads Bar's Grill.
const READS_BAR: (&str, &str) = ("studio/bar/tests/reads_bar.luau", "print(Kit.Bar.Grill)");
/// The mesh catalogue's files no suite reads.
const MESH_FILES: [&str; 2] = ["tools/meshes/gen_catalogue_meshes.py", "tools/meshes/ids.json"];

/// A sibling of Kit's module list by its module name (`KitFood`), so the fixture uses the paths the tool knows.
fn sibling(name: &str) -> &'static str {
    KIT_MODULES
        .iter()
        .copied()
        .find(|path| path.ends_with(&format!("/{name}.luau")))
        .unwrap()
}

/// Kit with Food a table module and Celeb a builder module, as Kit's siblings are.
fn kit_split() -> String {
    KIT_WHOLE
        .replace(
            "Kit.Food = {\n\tHeat = 3,\n\tName = \"grill\",\n}\n",
            "Kit.Food = require(script.Parent.KitFood)\n",
        )
        .replace(
            "Kit.Celeb = {\n\tCount = Plan.N,\n}\n",
            "local applyCeleb = require(script.Parent.KitCeleb)\napplyCeleb(Kit, Plan)\n",
        )
}

const FOOD_MODULE: &str = "return {\n\tHeat = 3,\n\tName = \"grill\",\n}\n";
const CELEB_MODULE: &str = "return function(Kit, Plan)\n\tKit.Celeb = {\n\t\tCount = Plan.N,\n\t}\nend\n";

fn git(dir: &Path, args: &[&str]) -> String {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
    String::from_utf8(out.stdout).unwrap().trim_end().to_owned()
}

fn write(dir: &Path, path: &str, text: &str) {
    let full = dir.join(path);
    fs::create_dir_all(full.parent().unwrap()).unwrap();
    fs::write(full, text).unwrap();
}

/// A repo on `main` with Kit whole, its plan, the stubs' host and the suites, `origin/main` at its one commit.
fn repo(name: &str) -> PathBuf {
    repo_with(name, KIT_WHOLE, &[])
}

/// A repo on `main` with `kit`, the plan, the stubs' host, the suites and `extra` suites.
fn repo_with(name: &str, kit: &str, extra: &[(&str, &str)]) -> PathBuf {
    let base = std::env::temp_dir().join(format!("whichsuites-kit-values-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&base);
    let dir = base.join("repo");
    fs::create_dir_all(&dir).unwrap();
    git(&dir, &["init", "-q", "-b", "main"]);
    git(&dir, &["config", "user.email", "t@t"]);
    git(&dir, &["config", "user.name", "t"]);
    write(&dir, KIT_ENTRY, kit);
    write(&dir, PLAN_FILE, "return { N = 2 }\n");
    write(&dir, KIT_STUBS_HOST, STUBS_HOST);
    for &(test, read) in SUITES.iter().chain(extra) {
        let header = format!("-- python3 studio/gates/luau_bundle.py {test} kit\nlocal Kit = ...\n{read}\n");
        write(&dir, test, &header);
    }
    git(&dir, &["add", "."]);
    git(&dir, &["commit", "-q", "-m", "base"]);
    let tip = git(&dir, &["rev-parse", "HEAD"]);
    git(&dir, &["update-ref", "refs/remotes/origin/main", &tip]);
    git(&dir, &["checkout", "-q", "-b", "feature"]);
    dir
}

/// Writes `files` and commits them.
fn commit(dir: &Path, files: &[(&str, &str)]) {
    for (path, text) in files {
        write(dir, path, text);
    }
    git(dir, &["add", "."]);
    git(dir, &["commit", "-q", "-m", "change"]);
}

/// The printed lines of the default selection in the repo.
fn lines(dir: &Path) -> Vec<String> {
    let hold = dir.join(HOLD_FILE).to_string_lossy().into_owned();
    let place = Place {
        cwd: dir,
        hold_file: &hold,
    };
    let (mut out, mut err) = (Vec::new(), Vec::new());
    let code = main_with("which_suites", &[], &place, &mut out, &mut err);
    assert_eq!(code, EXIT_OK, "{}", String::from_utf8_lossy(&err));
    String::from_utf8(out).unwrap().lines().map(str::to_owned).collect()
}

/// The suites a run line names.
fn named(line: &str) -> Vec<String> {
    let words: Vec<&str> = line.split_whitespace().collect();
    words
        .windows(2)
        .filter(|w| w[0] == ONLY)
        .map(|w| w[1].to_owned())
        .collect()
}

/// The suite name of a test path (its path under studio/).
fn suite(test: &str) -> String {
    test.trim_start_matches("studio/").to_owned()
}

fn split(dir: &Path) {
    let kit = kit_split();
    commit(
        dir,
        &[
            (KIT_ENTRY, &kit),
            (sibling("KitFood"), FOOD_MODULE),
            (sibling("KitCeleb"), CELEB_MODULE),
        ],
    );
}

#[test]
fn a_move_with_every_value_the_same_selects_no_kit_reader() {
    let dir = repo("move");
    split(&dir);
    let out = lines(&dir);
    assert!(
        named(&out[0]).is_empty(),
        "a values-identical move picked Kit readers: {out:?}"
    );
    assert!(out.iter().any(|l| l.contains("all the same")), "{out:?}");
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}

#[test]
fn one_siblings_value_change_selects_only_that_sections_readers() {
    let dir = repo("sibling-value");
    split(&dir);
    git(&dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
    commit(
        &dir,
        &[(sibling("KitFood"), &FOOD_MODULE.replace("Heat = 3", "Heat = 4"))],
    );
    let out = lines(&dir);
    assert_eq!(
        named(&out[0]),
        [suite(SUITES[0].0)],
        "a reader of another block, or a suite naming the field on another table, was picked: {out:?}"
    );
    let wider = out.iter().find(|l| l.starts_with("wider")).expect("no wider line");
    assert!(named(wider).contains(&suite(SUITES[3].0)), "{out:?}");
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}

#[test]
fn a_functions_code_change_selects_its_reader() {
    let dir = repo("function");
    commit(&dir, &[(KIT_ENTRY, &KIT_WHOLE.replace("n * 2", "n + n + 1"))]);
    let out = lines(&dir);
    assert!(named(&out[0]).contains(&suite(SUITES[2].0)), "{out:?}");
    assert!(!named(&out[0]).contains(&suite(SUITES[0].0)), "{out:?}");
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}

#[test]
fn files_no_suite_reads_select_nothing() {
    let dir = repo("meshes");
    commit(&dir, &[(MESH_FILES[0], "print('meshes')\n"), (MESH_FILES[1], "{}\n")]);
    let out = lines(&dir);
    assert!(
        named(&out[0]).is_empty() && !out.iter().any(|l| l.contains("full suite")),
        "{out:?}"
    );
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}

#[test]
fn a_table_two_blocks_share_selects_both_blocks_readers() {
    let dir = repo_with("shared", KIT_SHARED, &[READS_BAR]);
    commit(&dir, &[(KIT_ENTRY, &KIT_SHARED.replace("Size = 1", "Size = 2"))]);
    let out = lines(&dir);
    assert!(
        named(&out[0]).contains(&suite(READS_BAR.0)),
        "a change in a table Bar shares with Food missed Bar's reader: {out:?}"
    );
    fs::remove_dir_all(dir.parent().unwrap()).unwrap();
}
