//! Drift of the port from `plans/render_plan.py` (brief 62 rule 2; dev only, deleted with the Python at the switch).
//! Each ported item carries a marker in its doc comment, `render_plan.py:LINE` and the Python name in backticks; this
//! test reads the Python's text through `pysource` and fails when
//! - a marker's line no longer holds that name's assignment or `def`;
//! - a ported assignment's expression, or a ported function's text, differs from the one the port followed (the
//!   committed `fixtures/render_plan_exprs.txt`, whitespace dropped);
//! - a literal exported constant's value differs from the Python's;
//! - a top-level Python name is neither ported nor listed in [`LATER`] or [`NOT_PORTED`].
//!
//! A marker may name a `class` (its whole text is followed), and a saved original (`_main_plan_orig`, listed in
//! [`ORIGINALS`]) follows the function's first `def`, before the 5c3 wrapper redefines the name.
//!
//! After porting a Python change, rewrite the fixture with
//! `cargo test -p plan --test drift -- --ignored bless_expressions` (from `tools/rs`). No Python runs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use plan::exported::exported;
use plan::value::Value;
use pysource::{PySource, PyValue};

/// render_plan.py, relative to the repository's top.
const RENDER_PLAN: &str = "plans/render_plan.py";
/// The fixture, relative to this crate.
const FIXTURE: &str = "tests/fixtures/render_plan_exprs.txt";
/// The marker's start; the line number, a space and the backticked name follow.
const MARKER: &str = "render_plan.py:";
/// A top-level function definition's first word, and an import's words (Python).
const DEF: &str = "def ";
const FROM: &str = "from ";
const IMPORT: &str = " import ";
/// A ported value's tolerance against the Python's literal (the literals read as doubles are exact).
const EXACT: f64 = 0.0;

/// Python names a later stage ports: the rest of the sheet's drawing and the checks (stage 2b onward).
const LATER: &[&str] = &[
    // sheet drawing (the floors' drawing and registries are ported)
    "build",
    "section",
    "legend",
    "notes",
    "north_scale",
    "avatar",
    // the checks and reports
    "extras_report",
    "rect_gap",
    "walk_obstacles",
    "walk_report",
    "clearance_report",
    "oval_gap",
    "corona_report",
    "umbra_spine_report",
    "overhead_report",
    "_vitrine_report",
    "wraps_report",
    "door_plates_report",
];

/// Python names never ported: imports, and the 5c3 `clearance_report` wrapper's saved original (the wrapper is ported
/// whole, with the checks).
const NOT_PORTED: &[&str] = &["escape", "Path", "_clearance_orig"];

/// Markers that name a saved original (`_x_orig = x` before the 5c3 wrapper redefines `x`): the marker's name, and the
/// function whose first `def` it follows.
const ORIGINALS: &[(&str, &str)] = &[("_main_plan_orig", "main_plan"), ("_lower_plan_orig", "lower_plan")];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

fn source() -> PySource {
    PySource::load(&repo(), RENDER_PLAN).unwrap()
}

/// Every marker in the crate's sources: (line, Python name), in file order.
fn markers() -> Vec<(usize, String)> {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("src");
    let mut files: Vec<PathBuf> = Vec::new();
    let mut stack = vec![dir];
    while let Some(d) = stack.pop() {
        for e in std::fs::read_dir(d).unwrap() {
            let p = e.unwrap().path();
            if p.is_dir() {
                stack.push(p);
            } else if p.extension().is_some_and(|x| x == "rs") {
                files.push(p);
            }
        }
    }
    files.sort();
    let mut out = Vec::new();
    for f in files {
        let text = std::fs::read_to_string(f).unwrap();
        for (_, rest) in text.match_indices(MARKER).map(|(i, _)| ((), &text[i + MARKER.len()..])) {
            let digits: String = rest.chars().take_while(char::is_ascii_digit).collect();
            let Some(name) = rest[digits.len()..]
                .strip_prefix(" `")
                .and_then(|r| r.split_once('`'))
                .map(|(n, _)| n)
            else {
                continue;
            };
            if !digits.is_empty() && name.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
                out.push((digits.parse().unwrap(), name.to_owned()));
            }
        }
    }
    out
}

/// Text with every whitespace character dropped.
fn squeeze(t: &str) -> String {
    t.split_whitespace().collect()
}

/// A top-level `def`'s text: its line through the line before the next non-blank line at column 0.
fn def_text(src: &PySource, line: usize) -> String {
    let lines: Vec<&str> = src.text().lines().collect();
    let mut end = line;
    while end < lines.len() && (lines[end].is_empty() || lines[end].starts_with([' ', '\t'])) {
        end += 1;
    }
    lines[line - 1..end].join("\n")
}

/// What the port followed for a marker: the assignment's expression, a function's text, or (for an assignment Python
/// later repeats or augments) the physical line itself. An error says why the marker no longer holds.
fn followed(src: &PySource, line: usize, name: &str) -> Result<String, String> {
    if let Some((_, function)) = ORIGINALS.iter().find(|(n, _)| *n == name) {
        let first = src
            .text()
            .lines()
            .position(|l| {
                l.strip_prefix(DEF)
                    .is_some_and(|r| r.starts_with(&format!("{function}(")))
            })
            .map(|i| i + 1);
        return if first == Some(line) {
            Ok(squeeze(&def_text(src, line)))
        } else {
            Err(format!(
                "the first `def {function}` is at line {first:?}, the port says {line}"
            ))
        };
    }
    if let Some(def) = src.function_line(name) {
        return if def == line {
            Ok(squeeze(&def_text(src, line)))
        } else {
            Err(format!("`def {name}` is at line {def}, the port says {line}"))
        };
    }
    if let Ok(s) = src.statement(name)
        && s.line == line
    {
        return Ok(squeeze(&src.expr(name).map_err(|e| e.to_string())?));
    }
    let text = src.text().lines().nth(line - 1).unwrap_or_default();
    if text.starts_with(&format!("class {name}")) {
        return Ok(squeeze(&def_text(src, line)));
    }
    let assigns = text
        .split_once('=')
        .is_some_and(|(targets, _)| targets.trim_end_matches('+').split(',').any(|t| t.trim() == name));
    if assigns {
        Ok(squeeze(text))
    } else {
        Err(format!("line {line} doesn't assign {name}: {text:?}"))
    }
}

/// The fixture's entries: "line name" to the followed text.
fn fixture() -> BTreeMap<String, String> {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE);
    std::fs::read_to_string(path)
        .unwrap()
        .lines()
        .map(|l| {
            let mut parts = l.splitn(3, '\t');
            let (line, name, text) = (
                parts.next().unwrap(),
                parts.next().unwrap(),
                parts.next().unwrap_or_default(),
            );
            (format!("{line} {name}"), text.to_owned())
        })
        .collect()
}

#[test]
fn every_marker_holds_and_matches_what_the_port_followed() {
    let src = source();
    let fixture = fixture();
    let mut failures = Vec::new();
    let marks = markers();
    assert!(!marks.is_empty(), "no markers found");
    for (line, name) in &marks {
        let key = format!("{line} {name}");
        match followed(&src, *line, name) {
            Err(why) => failures.push(format!("{name}: {why}")),
            Ok(text) => match fixture.get(&key) {
                None => failures.push(format!(
                    "{key}: not in {FIXTURE}; bless it once the port follows the Python"
                )),
                Some(want) if *want != text => failures.push(format!(
                    "{key}: render_plan.py now reads {text:?}, the port followed {want:?}; port the change, then bless"
                )),
                Some(_) => {}
            },
        }
    }
    let marked: BTreeSet<String> = marks.iter().map(|(l, n)| format!("{l} {n}")).collect();
    failures.extend(
        fixture
            .keys()
            .filter(|k| !marked.contains(*k))
            .map(|k| format!("{k}: in the fixture, no marker")),
    );
    assert!(
        failures.is_empty(),
        "{} drift(s):\n{}",
        failures.len(),
        failures.join("\n")
    );
}

/// Whether a ported value equals the Python literal's.
fn same(ours: &Value, theirs: &PyValue) -> bool {
    match (ours, theirs) {
        (Value::Num(n), PyValue::Number(v)) => (n.f() - v).abs() <= EXACT,
        (Value::Seq(a), PyValue::Tuple(b)) => a.len() == b.len() && a.iter().zip(b).all(|(x, y)| same(x, y)),
        _ => false,
    }
}

#[test]
fn literal_exported_values_match_the_python() {
    let src = source();
    let mut checked = 0;
    let mut failures = Vec::new();
    for (name, value) in exported() {
        if let Ok(theirs) = src.value(name, &[]) {
            checked += 1;
            if !same(&value, &theirs) {
                failures.push(format!("{name}: ours {value:?}, render_plan.py {theirs:?}"));
            }
        }
    }
    assert!(checked > 0, "no literal was read");
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

/// render_plan.py's top-level names: each column-0 assignment target (confirmed through `pysource`, or an augmented
/// one), each `def` and `class`, and each `from ... import` name.
fn top_level_names(src: &PySource) -> BTreeSet<String> {
    let mut names = BTreeSet::new();
    for line in src.text().lines() {
        if let Some((_, imported)) = line.strip_prefix(FROM).and_then(|rest| rest.split_once(IMPORT)) {
            names.extend(imported.split(',').map(|n| n.trim().to_owned()));
        } else if let Some(rest) = line.strip_prefix(DEF).or_else(|| line.strip_prefix("class ")) {
            names.insert(rest.split(['(', ':']).next().unwrap_or_default().to_owned());
        } else if line.starts_with(|c: char| c.is_ascii_alphabetic() || c == '_')
            && let Some((targets, _)) = line.split_once('=')
            && !targets.contains(['(', '[', '"', '\''])
        {
            names.extend(
                targets
                    .trim_end_matches('+')
                    .split(',')
                    .map(|t| t.trim().to_owned())
                    .filter(|t| !t.is_empty() && t.chars().all(|c| c.is_ascii_alphanumeric() || c == '_')),
            );
        }
    }
    names
}

#[test]
fn every_render_plan_name_is_ported_or_listed() {
    let python = top_level_names(&source());
    let ported: BTreeSet<String> = markers().into_iter().map(|(_, n)| n).collect();
    let listed: BTreeSet<String> = LATER.iter().chain(NOT_PORTED).map(|s| (*s).to_owned()).collect();
    let both: Vec<_> = ported.intersection(&listed).collect();
    assert!(both.is_empty(), "ported and listed: {both:?}");
    let known: BTreeSet<String> = ported.union(&listed).cloned().collect();
    let new: Vec<_> = python.difference(&known).collect();
    let gone: Vec<_> = known.difference(&python).collect();
    assert!(
        new.is_empty() && gone.is_empty(),
        "render_plan.py names to port or list: {new:?}; gone: {gone:?}"
    );
}

/// Writes the fixture from the markers and the Python's current text (the command is in this file's doc).
#[test]
#[ignore = "writes the fixture"]
fn bless_expressions() {
    let src = source();
    let mut lines: Vec<String> = markers()
        .into_iter()
        .map(|(line, name)| {
            let text = followed(&src, line, &name).unwrap_or_else(|why| panic!("{name}: {why}"));
            format!("{line}\t{name}\t{text}")
        })
        .collect();
    lines.sort();
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE);
    std::fs::write(path, lines.join("\n") + "\n").unwrap();
}

/// export_luau.py, relative to the repository's top.
const EXPORT_LUAU: &str = "plans/export_luau.py";

/// The exporter's ported values: its two widths and its header lines, as `plan::export` holds them.
#[test]
fn export_luau_values_match() {
    let src = PySource::load(&repo(), EXPORT_LUAU).unwrap();
    let widths = [
        ("COLUMN_WIDTH", plan::export::COLUMN_WIDTH),
        ("TAB_WIDTH", plan::export::TAB_WIDTH),
    ];
    for (name, ours) in widths {
        let theirs = src.number(name, &[]).unwrap();
        assert!(
            (theirs - f64::from(u32::try_from(ours).unwrap())).abs() <= EXACT,
            "{name}: {theirs} vs {ours}"
        );
    }
    for line in plan::export::HEADER {
        let quoted = format!("\"{line}\"");
        assert!(src.text().contains(&quoted), "{EXPORT_LUAU} no longer writes {quoted}");
    }
}
