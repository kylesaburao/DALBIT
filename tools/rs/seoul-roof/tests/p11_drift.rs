//! Drift (brief 62 rule 2) for package P11's envelopes: the Python constants `seoul_roof::envelopes` ports, against the
//! Python's text today. Dev-only: deleted with the Python at the switch.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::{PySource, strings};
use seoul_roof::envelopes::tiles::TILE_SAMPLES;
use seoul_roof::envelopes::{ENV_MOUTH, ENV_PREFIX, ENV_SHELL, ENV_SPINE, ENV_TOWER_EDGE, JOINT_TOL_NAME};

#[test]
fn the_envelope_values_match_the_python() {
    let t = PySource::load(&support::repo(), "studio/context/seoul_roof_envelopes.py").unwrap();
    assert_eq!(t.number("TILE_SAMPLES", &[]).unwrap(), f64::from(TILE_SAMPLES));
    for (name, v) in [
        ("ENV_SPINE", ENV_SPINE),
        ("ENV_MOUTH", ENV_MOUTH),
        ("ENV_TOWER_EDGE", ENV_TOWER_EDGE),
        ("ENV_SHELL", ENV_SHELL),
    ] {
        assert_eq!(strings(&t.expr(name).unwrap()), [v], "{name}");
    }
    assert_eq!(strings(&t.expr("ENV_ID").unwrap()), [format!("{ENV_PREFIX}.%s.%03d")]);
    assert_eq!(t.expr("SPRING_ZONE").unwrap(), "dims.ENVELOPE_SEG");
    assert_eq!(
        t.expr("JOINT_TOL").unwrap(),
        format!("house.kit_detail({JOINT_TOL_NAME:?})")
    );
}
