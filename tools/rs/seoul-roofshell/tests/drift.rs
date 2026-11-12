//! Drift of the ported constants (b5's rule: the tool never reads Python at run time; this dev-only test does): each
//! `consts` value and `TURN` against its line in `studio/context/seoul_roof_geom.py`. When the Python is gone (the
//! tool has switched), there is nothing to drift from and the test says so.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use seoul_roofshell::consts::{
    ARRIVAL_TOL, BLEND_STEPS, EPS, FAN_MARGIN, FAN_MAX_REACH, FAN_MIN_R, LANDING_TOL, NEAR_TOL, SEAT_STEPS,
    SMOOTH_POWER, TANGENT_STEP,
};

/// The Python module, from this crate's folder.
const PYTHON: &str = "../../../studio/context/seoul_roof_geom.py";

/// The text after `NAME = ` on the module-level line assigning NAME alone, its comment stripped.
fn assigned<'a>(text: &'a str, name: &str) -> &'a str {
    let head = format!("{name} = ");
    let line = text
        .lines()
        .find(|l| l.starts_with(&head))
        .unwrap_or_else(|| panic!("no line assigns {name}"));
    line[head.len()..].split('#').next().unwrap().trim()
}

#[test]
fn constants_match_the_python() {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(PYTHON);
    let Ok(text) = std::fs::read_to_string(&path) else {
        println!("{} is gone: no Python to drift from", path.display());
        return;
    };
    let floats = [
        ("EPS", EPS),
        ("BLEND_STEPS", BLEND_STEPS),
        ("SMOOTH_POWER", SMOOTH_POWER),
        ("NEAR_TOL", NEAR_TOL),
        ("TANGENT_STEP", TANGENT_STEP),
        ("FAN_MARGIN", FAN_MARGIN),
        ("FAN_MIN_R", FAN_MIN_R),
        ("FAN_MAX_REACH", FAN_MAX_REACH),
        ("ARRIVAL_TOL", ARRIVAL_TOL),
        ("LANDING_TOL", LANDING_TOL),
    ];
    for (name, value) in floats {
        let py: f64 = assigned(&text, name).parse().unwrap();
        assert_eq!(py, value, "{name}");
    }
    assert_eq!(assigned(&text, "SEAT_STEPS").parse::<usize>().unwrap(), SEAT_STEPS);
    assert_eq!(assigned(&text, "TURN"), "2.0 * math.pi", "TURN is std's TAU");
}
