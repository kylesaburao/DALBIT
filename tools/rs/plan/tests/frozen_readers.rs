//! The guard for the read-only `plans/render_plan.py`. The layout is made in this crate, but two Python readers still
//! take plan constants from that file until they are ported, so each constant they read must stay equal to this
//! crate's value for it:
//! - build_anims (`studio/anim`): `plan_value("NAME")` reads `NAME` from the file's text (`anims/sources.py`);
//! - the Seoul Python generators (`studio/context`): `RP["NAME"]`, where `RP` is the file run as a module
//!   (`seoul_towers_layout.py`).
//!
//! The names are found by reading those sources, never from a list here. Each value is the Python's own: one
//! `python3 -I` run of the file as a module (as `RP` is), its `repr` read back through `pysource`, so a constant the
//! file computes from others (`Z_SOFFIT`, `LOBBY`) is read as the readers see it. A mismatch fails with the reader and
//! the name, and the fix is to change the constant in `plans/render_plan.py` too (the one edit allowed there) until its
//! reader is ported. The test is deleted with the file.
//!
//! Run: `cargo test -p plan --test frozen_readers` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};
use std::process::Command;

use plan::exported::exported;
use plan::value::Value;
use pysource::{PySource, PyValue};
use regex::Regex;

/// render_plan.py, relative to the repository's top.
const RENDER_PLAN: &str = "plans/render_plan.py";
/// build_anims' folder and the call that reads a plan constant (the name is the quoted argument).
const ANIM_DIR: &str = "studio/anim";
const ANIM_READ: &str = r#"plan_value\("([A-Za-z_0-9]+)"\)"#;
/// The Seoul generators' folder and the subscript that reads one (`RP` is render_plan.py run as a module).
const CONTEXT_DIR: &str = "studio/context";
const CONTEXT_READ: &str = r#"\bRP\["([A-Za-z_0-9]+)"\]"#;
/// The Python run that prints `NAME`, a tab and the `repr` of each named constant of render_plan.py (`MISSING` for a
/// name the file doesn't define); the names are its arguments.
const PRINT_VALUES: &str = r#"
import runpy, sys
ns = runpy.run_path(sys.argv[1], run_name="notmain")
for name in sys.argv[2:]:
    print(name, repr(ns[name]) if name in ns else "MISSING", sep="\t")
"#;
/// What the run prints for a name the file doesn't define.
const MISSING: &str = "MISSING";
/// A ported value's tolerance against the Python's (the Python's literals read as doubles are exact).
const EXACT: f64 = 0.0;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

/// Every `.py` file under `dir` (relative to the repository's top), sorted.
fn python_files(dir: &str) -> Vec<PathBuf> {
    let mut files = Vec::new();
    let mut stack = vec![repo().join(dir)];
    while let Some(d) = stack.pop() {
        for entry in std::fs::read_dir(d).unwrap() {
            let path = entry.unwrap().path();
            if path.is_dir() {
                stack.push(path);
            } else if path.extension().is_some_and(|x| x == "py") {
                files.push(path);
            }
        }
    }
    files.sort();
    files
}

/// The names `pattern` (one capture group) finds in `text`.
fn names_in(pattern: &str, text: &str) -> BTreeSet<String> {
    Regex::new(pattern)
        .unwrap()
        .captures_iter(text)
        .map(|c| c[1].to_owned())
        .collect()
}

/// Each name the sources under `dir` read with `pattern`, with the files that read it (relative to the top).
fn readers(dir: &str, pattern: &str) -> BTreeMap<String, BTreeSet<String>> {
    let top = repo();
    let mut found: BTreeMap<String, BTreeSet<String>> = BTreeMap::new();
    for file in python_files(dir) {
        let text = std::fs::read_to_string(&file).unwrap();
        for name in names_in(pattern, &text) {
            let rel = file.strip_prefix(&top).unwrap().display().to_string();
            found.entry(name).or_default().insert(rel);
        }
    }
    found
}

/// Whether this crate's value equals the Python's.
fn same(ours: &Value, theirs: &PyValue) -> bool {
    match (ours, theirs) {
        (Value::Num(n), PyValue::Number(v)) => (n.f() - v).abs() <= EXACT,
        (Value::Seq(a), PyValue::Tuple(b)) => a.len() == b.len() && a.iter().zip(b).all(|(x, y)| same(x, y)),
        _ => false,
    }
}

/// The Python's value of each name in render_plan.py, read from one run of the file; an error says why a name has none.
fn python_values(names: &[&String]) -> BTreeMap<String, Result<PyValue, String>> {
    let out = Command::new("python3")
        .args(["-I", "-c", PRINT_VALUES, RENDER_PLAN])
        .args(names)
        .current_dir(repo())
        .output()
        .unwrap_or_else(|e| panic!("python3 can't run: {e}"));
    assert!(
        out.status.success(),
        "python3 failed on {RENDER_PLAN}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(|line| {
            let (name, repr) = line.split_once('\t').unwrap();
            let value = if repr == MISSING {
                Err(format!("{RENDER_PLAN} defines no {name}"))
            } else {
                PySource::from_text("value.py", &format!("V = {repr}\n"))
                    .value("V", &[])
                    .map_err(|why| format!("{name} = {repr} can't be read: {why}"))
            };
            (name.to_owned(), value)
        })
        .collect()
}

/// One failure line per name whose value here differs from render_plan.py's, or that either side lacks. `who` names
/// the reader (`build_anims`) with its `verb` (`reads`) and `until` says when it stops reading the file, for the
/// message.
fn mismatches(who: &str, verb: &str, until: &str, reads: &BTreeMap<String, BTreeSet<String>>) -> Vec<String> {
    let python = python_values(&reads.keys().collect::<Vec<_>>());
    let ours: BTreeMap<&str, Value> = exported().into_iter().collect();
    let mut failures = Vec::new();
    for (name, files) in reads {
        let files = files.iter().cloned().collect::<Vec<_>>().join(", ");
        let fix = format!("{who} {verb} {name} from {RENDER_PLAN}: change it there too until {until} ({files})");
        match (ours.get(name.as_str()), &python[name]) {
            (None, _) => failures.push(format!("{fix}: the crate exports no {name}")),
            (_, Err(why)) => failures.push(format!("{fix}: {why}")),
            (Some(value), Ok(theirs)) if !same(value, theirs) => {
                failures.push(format!("{fix}: the crate has {value:?}, {RENDER_PLAN} has {theirs:?}"));
            }
            _ => {}
        }
    }
    failures
}

fn assert_guarded(who: &str, verb: &str, until: &str, dir: &str, pattern: &str) {
    let reads = readers(dir, pattern);
    assert!(!reads.is_empty(), "no {who} read of a plan constant found under {dir}");
    let failures = mismatches(who, verb, until, &reads);
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn build_anims_reads_what_the_crate_has() {
    assert_guarded("build_anims", "reads", "build_anims is ported", ANIM_DIR, ANIM_READ);
}

#[test]
fn the_seoul_generators_read_what_the_crate_has() {
    assert_guarded(
        "the Seoul Python generators",
        "read",
        "they are ported",
        CONTEXT_DIR,
        CONTEXT_READ,
    );
}

#[test]
fn the_patterns_read_the_calls_the_readers_write() {
    let anims = r#"A, B = plan_value("SEAT_Z"), plan_value("HOOD_R")  # plan_value(name) is the def"#;
    assert_eq!(
        names_in(ANIM_READ, anims),
        BTreeSet::from(["SEAT_Z".to_owned(), "HOOD_R".to_owned()])
    );
    let context = r#"X = RP["CORE"][0] + TL.RP["Z_MAIN"] + NRP["NO"]"#;
    assert_eq!(
        names_in(CONTEXT_READ, context),
        BTreeSet::from(["CORE".to_owned(), "Z_MAIN".to_owned()])
    );
}

#[test]
fn a_failure_names_the_reader_the_constant_and_the_fix() {
    let reads = BTreeMap::from([(
        "NO_SUCH_CONSTANT".to_owned(),
        BTreeSet::from(["studio/anim/x.py".to_owned()]),
    )]);
    let failures = mismatches("build_anims", "reads", "build_anims is ported", &reads);
    assert_eq!(failures.len(), 1);
    assert!(
        failures[0].starts_with(
            "build_anims reads NO_SUCH_CONSTANT from plans/render_plan.py: change it there too until build_anims is ported"
        ),
        "{failures:?}"
    );
}
