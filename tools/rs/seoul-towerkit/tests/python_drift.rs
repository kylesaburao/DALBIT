//! Dev-only drift check (b5's rule): each Python constant this crate ports as a Rust const is read from the Python's
//! text and must equal it. The Python is never read at run time; when it is deleted, this test goes with it.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use seoul_towerkit::eave::{MIN_POINTS, STRAIGHT_TOL};
use seoul_towerkit::fins::ON_FIN;
use seoul_towerkit::needle::{COURSES, FIN_PROJ, FIN_THICK, FIN_TOPS, SHAFT_FOOT, SHAFT_TOP, TOP_Z};
use seoul_towerkit::plan::EPS;
use seoul_towerkit::stone::{FOLD_EPS, ROOF_GEOM_EPS};

fn context(file: &str) -> String {
    let path: PathBuf = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../../studio/context")
        .join(file);
    std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("{}: {e}", path.display()))
}

/// The numbers in the text of `NAME = ...` (a top-level assignment), up to its comment.
fn numbers(text: &str, name: &str) -> Vec<f64> {
    let start = text
        .lines()
        .position(|l| l.starts_with(&format!("{name} ")) || l.starts_with(&format!("{name}:")))
        .unwrap_or_else(|| panic!("no {name}"));
    let mut out = Vec::new();
    let mut depth = 0i32;
    for line in text.lines().skip(start) {
        let code = line.split('#').next().unwrap();
        let rhs = if out.is_empty() && depth == 0 {
            code.split_once(" = ").map_or("", |(_, r)| r)
        } else {
            code
        };
        for token in rhs.split(|c: char| c == ',' || c == '(' || c == ')' || c.is_whitespace()) {
            if let Ok(x) = token.parse::<f64>() {
                out.push(x);
            }
        }
        depth += i32::try_from(rhs.matches('(').count()).unwrap() - i32::try_from(rhs.matches(')').count()).unwrap();
        if depth <= 0 {
            break;
        }
    }
    out
}

#[test]
fn needle_constants_match_the_python() {
    let text = context("seoul_tower_needle_spec.py");
    for (name, value) in [
        ("SHAFT_FOOT", SHAFT_FOOT),
        ("SHAFT_TOP", SHAFT_TOP),
        ("TOP_Z", TOP_Z),
        ("FIN_THICK", FIN_THICK),
        ("FIN_PROJ", FIN_PROJ),
    ] {
        assert_eq!(numbers(&text, name), vec![value], "{name}");
    }
    assert_eq!(numbers(&text, "FIN_TOPS"), FIN_TOPS.to_vec());
    let courses: Vec<f64> = COURSES.iter().flat_map(|c| [c.0, c.1, c.2, c.3]).collect();
    // The annotation's numbers (none) precede the table's.
    assert_eq!(numbers(&text, "COURSES"), courses);
}

#[test]
fn tolerances_match_the_python() {
    assert_eq!(numbers(&context("seoul_towerkit_face.py"), "EPS"), vec![EPS]);
    assert_eq!(numbers(&context("seoul_roof_geom.py"), "EPS"), vec![ROOF_GEOM_EPS]);
    assert_eq!(numbers(&context("seoul_roof_kit_faces.py"), "FOLD_EPS"), vec![FOLD_EPS]);
    assert_eq!(numbers(&context("seoul_roof_fin_holes.py"), "ON_FIN"), vec![ON_FIN]);
    assert_eq!(
        numbers(&context("seoul_towers_rows.py"), "RIGHT_TOL"),
        vec![STRAIGHT_TOL]
    );
    assert_eq!(
        numbers(&context("seoul_towerkit_form.py"), "MIN_POINTS"),
        vec![MIN_POINTS as f64]
    );
    assert!(context("seoul_towerkit_eave.py").contains("STRAIGHT_TOL = TR.RIGHT_TOL"));
}
