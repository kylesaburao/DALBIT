//! The rig members' constants (package PR3) held to their Python text, so a Python edit fails `cargo test` until the
//! port follows: the ring detail and materials (`seoul_production_rig.py`), the ring sections and house rings
//! (`seoul_production_rings.py`, `seoul_production_rigtable.py`, `seoul_production.py`), the rams
//! (`seoul_production_rams.py`), the hangers and saddles (`seoul_production_spines.py`, `seoul_roof_ribs_layout.py`),
//! the archive roles read and `STRIP_BREAK_CLEAR` (`seoul_production_strips.py`).
//!
//! `cargo test -p seoul-production --test rig_drift`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use pysource::{Binding, PySource, PyValue};
use seoul_production::frame::TECHNICAL;
use seoul_production::frame::ring::{
    MATERIALS, RING_CHORD_D, RING_CHORD_MIN_DEPTH, RING_COLLAR_COVER, RING_COLLAR_L, RING_COLLAR_T,
};
use seoul_production::names::rows::{ID_SEP, numbered, source};
use seoul_production::rig::cross::ROLE_CROSS;
use seoul_production::rig::hangers::{HANG_TOL, PARALLEL, ROLE_PRIMARY_HANGER, SADDLE_SET, SADDLE_SLOPE_MIN};
use seoul_production::rig::pa::{
    AUDIENCE_AZIMUTH, ROLE_PA_CARRIER, ROLE_PA_HANGER, ROLE_PA_MODULE, ROLE_STAGE, STRIP_BREAK_CLEAR,
};
use seoul_production::rig::rams::{
    FIXED_BACK, FIXED_DROP, FIXED_H, FIXED_PROUD, FIXED_RUN, RING_COLLAR_CLEAR, RING_H, RING_REACH, RING_TOP_INSET,
    RING_W, ROD_D, ROD_OVERLAP, ROD_STOP, SIDE_CLEAR, SIDES, SLEEVE_D, SLEEVE_END_CLEAR, TRAVEL_PATH,
};
use seoul_production::rig::rings::{
    BRIEF43_THICKEN, INNER_FACE_KEPT, NEW_RING_ROLE, NEW_RINGS, RING_ROLES, RING_SAG_SHARE, THICKEN, THIN,
};

const PRODUCTION: &str = "studio/context/seoul_production.py";
const RIG: &str = "studio/context/seoul_production_rig.py";
const RIGTABLE: &str = "studio/context/seoul_production_rigtable.py";
const RINGS: &str = "studio/context/seoul_production_rings.py";
const RAMS: &str = "studio/context/seoul_production_rams.py";
const SPINES: &str = "studio/context/seoul_production_spines.py";
const STRIPS: &str = "studio/context/seoul_production_strips.py";
const RIBS_LAYOUT: &str = "studio/context/seoul_roof_ribs_layout.py";
/// The class holding the archive role names.
const ROLE_CLASS: &str = "Role";
/// A `%03d` id pattern's number field.
const NUMBER_FIELD: &str = "%03d";

fn py(file: &str) -> PySource {
    PySource::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."), file).unwrap()
}

fn bits(a: f64, b: f64, what: &str) {
    assert_eq!(a.to_bits(), b.to_bits(), "{what}: port {a:?}, Python {b:?}");
}

fn literals(src: &PySource, list: &[(&str, f64)]) {
    for &(name, port) in list {
        bits(port, src.number(name, &[]).unwrap(), name);
    }
}

fn role(src: &PySource, name: &str) -> String {
    match src.class_attr(ROLE_CLASS, name).unwrap() {
        PyValue::Str(s) => s,
        other => panic!("Role.{name} is {other:?}"),
    }
}

/// A `<stem>.%03d` pattern's stem, as `numbered` fills it.
fn pattern(stem: &str) -> String {
    format!("{stem}{ID_SEP}{NUMBER_FIELD}")
}

#[test]
fn the_ring_detail_is_the_pythons() {
    let rig = py(RIG);
    literals(
        &rig,
        &[
            ("RING_COLLAR_L", RING_COLLAR_L),
            ("RING_COLLAR_T", RING_COLLAR_T),
            ("RING_COLLAR_COVER", RING_COLLAR_COVER),
            ("RING_CHORD_MIN_DEPTH", RING_CHORD_MIN_DEPTH),
            ("RING_CHORD_D", RING_CHORD_D),
        ],
    );
    let [(structural, _), (steel_light, _)] = MATERIALS;
    assert_eq!(rig.string("MATERIAL_STRUCTURAL").unwrap(), structural);
    assert_eq!(rig.string("MATERIAL_STEEL_LIGHT").unwrap(), steel_light);
    let finish: String = py(PRODUCTION).expr("FINISH").unwrap().split_whitespace().collect();
    assert!(
        finish.contains(&format!("technical=PALETTE+\"{TECHNICAL}\"")),
        "FINISH's technical"
    );
}

#[test]
fn the_ring_sections_are_the_pythons() {
    let (production, rings, table) = (py(PRODUCTION), py(RINGS), py(RIGTABLE));
    bits(
        RING_SAG_SHARE,
        production.number("RING_SAG_SHARE", &[]).unwrap(),
        "RING_SAG_SHARE",
    );
    production
        .expect(
            "RING_ROLES",
            "(Role.PRODUCTION_RING, Role.SECONDARY_RING, Role.TERTIARY_RING)",
        )
        .unwrap();
    let names = ["PRODUCTION_RING", "SECONDARY_RING", "TERTIARY_RING"];
    assert_eq!(RING_ROLES, names.map(|n| role(&production, n)));
    table
        .expect("INNER_FACE_KEPT", "frozenset((Role.PRODUCTION_RING,))")
        .unwrap();
    assert_eq!(INNER_FACE_KEPT, [role(&production, "PRODUCTION_RING")]);
    literals(&rings, &[("BRIEF43_THICKEN", BRIEF43_THICKEN), ("THIN", THIN)]);
    let bound = [
        Binding {
            name: "BRIEF43_THICKEN",
            value: BRIEF43_THICKEN,
        },
        Binding {
            name: "THIN",
            value: THIN,
        },
    ];
    bits(THICKEN, rings.number("THICKEN", &bound).unwrap(), "THICKEN");
    bits(
        f64::from(NEW_RINGS),
        rings.number("NEW_RINGS", &[]).unwrap(),
        "NEW_RINGS",
    );
    assert_eq!(rings.string("NEW_RING_ROLE").unwrap(), NEW_RING_ROLE);
    assert_eq!(rings.string("NEW_RING_ID").unwrap(), pattern(source::OUTER_RING));
    assert!(numbered(source::OUTER_RING, 1).ends_with(".001"));
}

#[test]
fn the_rams_are_the_pythons() {
    let rams = py(RAMS);
    literals(
        &rams,
        &[
            ("SLEEVE_D", SLEEVE_D),
            ("ROD_D", ROD_D),
            ("SIDE_CLEAR", SIDE_CLEAR),
            ("FIXED_BACK", FIXED_BACK),
            ("FIXED_DROP", FIXED_DROP),
            ("FIXED_RUN", FIXED_RUN),
            ("FIXED_H", FIXED_H),
            ("FIXED_PROUD", FIXED_PROUD),
            ("RING_REACH", RING_REACH),
            ("RING_H", RING_H),
            ("RING_TOP_INSET", RING_TOP_INSET),
            ("RING_COLLAR_CLEAR", RING_COLLAR_CLEAR),
            ("ROD_OVERLAP", ROD_OVERLAP),
            ("ROD_STOP", ROD_STOP),
            ("SLEEVE_END_CLEAR", SLEEVE_END_CLEAR),
        ],
    );
    rams.expect("RING_W", "SLEEVE_D").unwrap();
    bits(RING_W, SLEEVE_D, "RING_W");
    rams.expect("SIDES", "(1, -1)").unwrap();
    assert_eq!(SIDES, [1.0, -1.0]);
    assert_eq!(Some(&rams.string("KIT_TRAVEL").unwrap().as_str()), TRAVEL_PATH.last());
    assert_eq!(rams.string("MATERIAL_TECHNICAL").unwrap(), "technical");
    bits(
        STRIP_BREAK_CLEAR,
        py(STRIPS).number("STRIP_BREAK_CLEAR", &[]).unwrap(),
        "STRIP_BREAK_CLEAR",
    );
}

#[test]
fn the_hangers_and_saddles_are_the_pythons() {
    let spines = py(SPINES);
    literals(
        &spines,
        &[
            ("HANG_TOL", HANG_TOL),
            ("SADDLE_SLOPE_MIN", SADDLE_SLOPE_MIN),
            ("SADDLE_SET", SADDLE_SET),
        ],
    );
    assert_eq!(
        spines.string("SADDLE_ID_FORMAT").unwrap(),
        pattern(source::HANGER_SADDLE)
    );
    assert_eq!(py(RIGTABLE).string("HANGER_ID").unwrap(), pattern(source::RING_HANGER));
    bits(PARALLEL, py(RIBS_LAYOUT).number("PARALLEL", &[]).unwrap(), "PARALLEL");
}

#[test]
fn the_roles_read_are_the_pythons() {
    let production = py(PRODUCTION);
    for (name, port) in [
        ("CROSS", ROLE_CROSS),
        ("PRIMARY_HANGER", ROLE_PRIMARY_HANGER),
        ("PA_CARRIER", ROLE_PA_CARRIER),
        ("PA_HANGER", ROLE_PA_HANGER),
        ("PA_MODULE", ROLE_PA_MODULE),
        ("STAGE", ROLE_STAGE),
    ] {
        assert_eq!(role(&production, name), port, "Role.{name}");
    }
    assert!(production.text().contains(&format!("\"{AUDIENCE_AZIMUTH}\"")));
}
