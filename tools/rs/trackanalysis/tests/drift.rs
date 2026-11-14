//! The ported constants against the Python they come from (`docs/detail-notes/show-control/tools/track_analysis.py`
//! and the cue picker's `pick.py`), read from its text while it exists: fails when the Python changes a constant the
//! port carries. Deleted with the Python. Not covered: the per-output hop and the header's generator and run
//! (`config`), which the regeneration flips away from the Python's values.
#![allow(clippy::unwrap_used, clippy::float_cmp)]

use std::fs;
use std::path::Path;

use pysource::PySource;
use trackanalysis::config::{HALL_FOLDER_ARG, HALL_SOURCE};
use trackanalysis::consts as c;

const PYTHON: &str = "docs/detail-notes/show-control/tools/track_analysis.py";
const PICK: &str = "docs/detail-notes/eclipse-cues/tools/pick.py";

/// The repo root, from this crate's folder (tools/rs/trackanalysis).
fn repo() -> &'static Path {
    Path::new(env!("CARGO_MANIFEST_DIR")).ancestors().nth(3).unwrap()
}

fn python() -> PySource {
    PySource::load(repo(), PYTHON).unwrap()
}

fn number(src: &PySource, name: &str) -> f64 {
    src.number(name, &[]).unwrap()
}

#[test]
fn the_method_constants_match_the_python() {
    let py = python();
    let numbers = [
        ("GRID", c::GRID),
        ("HOLE_MAX", c::HOLE_MAX),
        ("LAG_MAX", c::LAG_MAX),
        ("TEMPO_STEP", c::TEMPO_STEP),
        ("TEMPO_SWING", c::TEMPO_SWING),
        ("LOCAL_STEP", c::LOCAL_STEP),
        ("LOCAL_CONTRAST", c::LOCAL_CONTRAST),
        ("LOCAL_MEDIAN", c::LOCAL_MEDIAN as f64),
        ("SMOOTH_CELLS", c::SMOOTH_CELLS as f64),
        ("DRIFT_CLEAR", c::DRIFT_CLEAR),
        ("DRIFT_GAIN", c::DRIFT_GAIN),
        ("PHASE_STEP", c::PHASE_STEP),
        ("PHASE_TOL", c::PHASE_TOL),
        ("NOVELTY_BARS", c::NOVELTY_BARS as f64),
        ("MIN_SECTION_BARS", c::MIN_SECTION_BARS as f64),
        ("HIGH_MARGIN_STEPS", c::HIGH_MARGIN_STEPS),
        ("BREAK_MARGIN_STEPS", c::BREAK_MARGIN_STEPS),
        ("DROP_MIN_ENERGY", c::DROP_MIN_ENERGY),
        ("MIN_COVERAGE", c::MIN_COVERAGE),
        ("ENERGY_SPAN_DB", c::ENERGY_SPAN_DB),
        ("PULSE_HIGH", c::PULSE_HIGH),
        ("PULSE_LOW", c::PULSE_LOW),
        ("PULSE_FLOOR", c::PULSE_FLOOR),
        ("MATCH_WINDOW", c::MATCH_WINDOW),
        ("COLUMN_WIDTH", c::COLUMN_WIDTH as f64),
        ("TAB_WIDTH", c::TAB_WIDTH as f64),
        ("SECONDS", c::SECONDS),
        ("DB", c::DB),
    ];
    for (name, value) in numbers {
        assert_eq!(number(&py, name), value, "{name}");
    }
    let change: Vec<f64> = c::CHANGE_BEATS.iter().map(|&b| b as f64).collect();
    let python_change: Vec<f64> = py
        .value("CHANGE_BEATS", &[])
        .unwrap()
        .items()
        .unwrap()
        .iter()
        .map(|v| v.as_number().unwrap())
        .collect();
    assert_eq!(python_change, change);
    let columns: Vec<String> = py
        .value("COLUMNS", &[])
        .unwrap()
        .items()
        .unwrap()
        .iter()
        .map(|v| v.as_str().unwrap().to_owned())
        .collect();
    assert_eq!(columns, c::COLUMNS);
    let ceil: Vec<String> = c::CEIL_DB.iter().map(|(n, d)| format!("\"{n}\": {d:?}")).collect();
    py.expect("CEIL_DB", &format!("{{{}}}", ceil.join(", "))).unwrap();
    py.expect("TRACK_REVISION_BITS", &format!("0x{:X}", c::TRACK_REVISION_BITS))
        .unwrap();
    assert_eq!(py.string("UNITS").unwrap(), c::UNITS);
    assert_eq!(py.string("HALL_SOURCE").unwrap(), HALL_SOURCE);
    assert_eq!(
        py.string("VENUE_KEY_PREFIX").unwrap(),
        trackanalysis::bundle::KEY_PREFIX
    );
    assert!(py.text().contains(&format!("\"%s %s {HALL_FOLDER_ARG}\"")));
}

#[test]
fn the_step_ratio_matches_the_picker() {
    let pick = PySource::load(repo(), PICK).unwrap();
    assert_eq!(number(&pick, "STEP"), c::STEP);
}

#[test]
fn the_header_is_the_pythons_with_its_command_as_one_field() {
    let text = fs::read_to_string(repo().join(PYTHON)).unwrap();
    let (_, rest) = text.split_once("HEADER = \"\"\"").unwrap();
    let (python_header, _) = rest.split_once("\"\"\"").unwrap();
    let ours = include_str!("../src/header.luau.txt");
    assert_eq!(python_header.replace("python3 -I {command}", "{command}"), ours);
}
