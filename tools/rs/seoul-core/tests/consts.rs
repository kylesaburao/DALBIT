//! The drift test of the datum constants (`seoul_core::consts`): each row's Python statement still assigns what the
//! Rust constant holds (a statement moved off its cited line is printed, not failed), and every Kit path resolves.
//! The Python is read here only, through `pysource`; the tool never reads a `.py` file.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use kit::Kit;
use pysource::{PySource, split_commas};
use seoul_core::consts::kit_refs::{KitDetail, entry_fingerprints, named_entries};
use seoul_core::consts::wall::{FULL_TURN, PIER_PHASE_DEG, PIER_PITCH_DEG, pier_bearings, pier_count};
use seoul_core::consts::{PyDatum, PyValue, datums, towers};

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The items inside `Name(...)` or `(...)`.
fn call_items(text: &str) -> Option<Vec<String>> {
    let open = text.find('(')?;
    let head = &text[..open];
    if !head.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '.') {
        return None;
    }
    let inner = text[open + 1..].strip_suffix(')')?;
    Some(split_commas(inner).into_iter().map(str::to_owned).collect())
}

/// A Python string literal's contents.
fn string_literal(text: &str) -> Option<&str> {
    let t = text.trim();
    ['"', '\''].iter().find_map(|q| t.strip_prefix(*q)?.strip_suffix(*q))
}

/// Whitespace removed, for comparing expressions.
fn squeeze(text: &str) -> String {
    text.chars().filter(|c| !c.is_whitespace()).collect()
}

/// The last operand of a `a + b + "c"` expression.
fn split_plus_last(rhs: &str) -> Option<&str> {
    rhs.rsplit_once('+').map(|(_, last)| last.trim())
}

/// Whether the value text `rhs` holds what the Rust constant holds.
fn matches_value(rhs: &str, value: PyValue) -> bool {
    let number = rhs.replace('_', "");
    match value {
        PyValue::Float(v) => number.parse::<f64>().is_ok_and(|p| p == v),
        PyValue::Int(v) => number.parse::<i64>().is_ok_and(|p| p == v),
        PyValue::Str(s) => string_literal(rhs) == Some(s),
        PyValue::Strs(list) => call_items(rhs).is_some_and(|items| {
            items.len() == list.len() && items.iter().zip(list).all(|(i, s)| string_literal(i) == Some(*s))
        }),
        PyValue::Expr(e) => squeeze(rhs) == squeeze(e),
        PyValue::Tail(s) => split_plus_last(rhs).is_some_and(|last| string_literal(last) == Some(s)),
        PyValue::CallOf(s) => {
            !rhs.starts_with('(')
                && call_items(rhs).is_some_and(|items| items.len() == 1 && string_literal(&items[0]) == Some(s))
        }
        PyValue::Function => true,
    }
}

/// The drift check of datum `d` against its file: an error when the name has no top-level statement (a `def` for a
/// function) or its value differs from what the Rust constant holds; `Some(line)` when the statement moved off the
/// cited line.
fn check(src: &PySource, d: &PyDatum) -> Result<Option<usize>, String> {
    let line = if d.value == PyValue::Function {
        src.function_line(d.name)
            .ok_or_else(|| format!("{}: no top-level def in {}", d.name, d.file))?
    } else {
        let st = src.statement(d.name).map_err(|e| e.to_string())?;
        let value = src.expr(d.name).map_err(|e| e.to_string())?;
        let rhs = match d.item {
            None => Some(value),
            Some(i) => call_items(&value).and_then(|items| items.get(i).cloned()),
        }
        .ok_or_else(|| format!("{}: its value isn't found", d.name))?;
        if !matches_value(&rhs, d.value) {
            return Err(format!(
                "{}: the Python assigns {rhs:?}, the Rust holds {:?}",
                d.name, d.value
            ));
        }
        st.line
    };
    Ok((line != d.line).then_some(line))
}

#[test]
fn every_datum_matches_its_python() {
    let mut texts = BTreeMap::new();
    let mut seen = BTreeSet::new();
    let mut count = 0;
    for d in datums() {
        assert!(
            seen.insert((d.file, d.name, d.item)),
            "{} in {} listed twice",
            d.name,
            d.file
        );
        let src = texts
            .entry(d.file)
            .or_insert_with(|| PySource::load(&repo(), d.file).unwrap());
        if let Some(line) = check(src, d).unwrap_or_else(|e| panic!("{e}")) {
            println!("consts: {} moved to {}:{line} (cited {})", d.name, d.file, d.line);
        }
        count += 1;
    }
    println!("consts: {count} datums checked");
}

const FILE: &str = "m.py";
const TEXT: &str = "\"\"\"doc\"\"\"\nA, B = 1.5, \"x\"   # a comment\nC = A * 2\nF = Fam(\"p\",\n        \"q\")\n\
T = (\"u\", \"v\")\n_K = \"K:\"\nD = _K + \"Band\"\nN = 400\nH = kit(\"H\")\n\ndef up():\n    \"\"\"Doc.\"\"\"\n    return A + 1\n\n\
X = 3\n";

fn datum(name: &'static str, line: usize, item: Option<usize>, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: FILE,
        line,
        item,
        value,
    }
}

#[test]
fn the_reader_finds_each_statement_form() {
    let src = PySource::from_text(FILE, TEXT);
    assert_eq!(src.statement("B").unwrap().line, 2);
    assert_eq!(src.statement("F").unwrap().text, "F = Fam(\"p\",\n        \"q\")");
    assert_eq!(src.function_line("up"), Some(12));
    assert!(src.statement("Z").is_err() && src.function_line("Z").is_none());
    for d in [
        datum("A", 2, None, PyValue::Float(1.5)),
        datum("B", 2, None, PyValue::Str("x")),
        datum("C", 3, None, PyValue::Expr("A*2")),
        datum("F", 4, Some(1), PyValue::Str("q")),
        datum("T", 6, None, PyValue::Strs(&["u", "v"])),
        datum("D", 8, None, PyValue::Tail("Band")),
        datum("N", 9, None, PyValue::Int(400)),
        datum("H", 10, None, PyValue::CallOf("H")),
        datum("up", 12, None, PyValue::Function),
    ] {
        assert_eq!(check(&src, &d), Ok(None), "{}", d.name);
    }
    assert_eq!(check(&src, &datum("A", 3, None, PyValue::Float(1.5))), Ok(Some(2)));
    assert!(check(&src, &datum("A", 2, None, PyValue::Float(1.6))).is_err());
    assert!(check(&src, &datum("F", 4, Some(0), PyValue::Str("q"))).is_err());
    assert!(check(&src, &datum("Z", 1, None, PyValue::Int(3))).is_err());
}

#[test]
fn the_kit_values_resolve() {
    let kit = Kit::load(&repo()).unwrap();
    let detail = KitDetail::load(&kit).unwrap();
    assert!(detail.joint_tol.value > 0.0 && detail.coplanar_set.value > detail.coplanar_tol.value);
    assert_eq!(entry_fingerprints(&kit).unwrap().len(), named_entries().len());
    let (band_h, _) = towers::band_h(&kit).unwrap();
    assert!(band_h > 0.0);
}

#[test]
fn the_pier_bearings_turn_once() {
    let bearings = pier_bearings();
    assert_eq!(bearings.len(), pier_count());
    assert_eq!(bearings[0], PIER_PHASE_DEG.rem_euclid(FULL_TURN));
    assert!(
        bearings
            .windows(2)
            .all(|w| (w[1] - w[0] - PIER_PITCH_DEG).abs() < f64::EPSILON * FULL_TURN)
    );
}
