//! `compounds::detail` held to its Python text, so a Python edit fails `cargo test` until the port follows: every
//! detail literal and tuple of `seoul_production_compounds.py` and the compounds' values of `seoul_production.py`
//! against their lines, the archive role names against `Role`, `PRODUCTION_ROLES` and `CABINET_KIND` in order, the
//! shift, the finishes, the detail and sub-model names and the house-id patterns.
//!
//! `cargo test -p seoul-production --test compounds_drift`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use pysource::{PySource, PyValue};
use seoul_production::compounds::detail::{
    ACCESS_SIDE, ALIGN_TOL, BASE_PLATE, BOLT, BRONZE, CAB_BASE, CAB_HANDLE, CAB_HANDLE_OFF, CAB_HEADER_AT, CAB_ROOF,
    CAB_SEAM, CAB_VENT, CAB_VENT_SHARE, CAB_VENT_SLATS, CABINET_HAZE, CAP_BRASS, CHUNK_LIMIT, CLIMB_ROOM_SHARE, COLLAR,
    COMPOUND_FIN_SHIFT, COMPOUND_SHIFT_Y, EPS, FENCE, FENCE_BAR_PITCH, FENCE_BAR_W, FENCE_FOOT, FENCE_POST_PITCH,
    FENCE_POST_W, FENCE_RAIL_H, FENCE_RAIL_LIFT, FIT_TOL, GATE_CLEARANCE, GATE_FOOT_CLEAR, GATE_KNUCKLE,
    GATE_KNUCKLE_AT, GATE_LATCH, GATE_SOUND, GATE_STILE_W, GRATING, GUARD_MID_AT, GUARD_POST, HATCH_GAP, HATCH_HANDLE,
    HATCH_HANDLE_DROP, HATCH_KNUCKLE, HATCH_KNUCKLE_AT, HATCH_T, KICK, L1_FLOOR_M, LADDER_CLEAR, LADDER_HANDHOLD_SHARE,
    LADDER_RUNG_D, PLINTH_BRASS, POST_TOL, QUARTER, SHACKLE_D, TOUCHING_BAR_PITCH, TRAY_CLAMP, part, role, sub,
};
use seoul_production::compounds::ladder::{AVATAR_H, BALUSTRADE_H};
use seoul_production::frame::TECHNICAL;
use seoul_production::names::rows::{model, source};

const PRODUCTION: &str = "studio/context/seoul_production.py";
const COMPOUNDS: &str = "studio/context/seoul_production_compounds.py";

fn py(file: &str) -> PySource {
    PySource::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."), file).unwrap()
}

fn bits(a: f64, b: f64, what: &str) {
    assert_eq!(a.to_bits(), b.to_bits(), "{what}: port {a:?}, Python {b:?}");
}

fn tuple(src: &PySource, name: &str) -> Vec<f64> {
    src.value(name, &[])
        .unwrap()
        .items()
        .unwrap_or_else(|| panic!("{name} isn't a tuple"))
        .iter()
        .map(|v| v.as_number().unwrap())
        .collect()
}

/// The detail scalars of `seoul_production_compounds.py`, by Python name.
const SCALARS: [(&str, f64); 22] = [
    ("FENCE_POST_W", FENCE_POST_W),
    ("FENCE_POST_PITCH", FENCE_POST_PITCH),
    ("FENCE_RAIL_H", FENCE_RAIL_H),
    ("FENCE_RAIL_LIFT", FENCE_RAIL_LIFT),
    ("FENCE_BAR_W", FENCE_BAR_W),
    ("FENCE_BAR_PITCH", FENCE_BAR_PITCH),
    ("GATE_FOOT_CLEAR", GATE_FOOT_CLEAR),
    ("GATE_STILE_W", GATE_STILE_W),
    ("HATCH_GAP", HATCH_GAP),
    ("HATCH_T", HATCH_T),
    ("HATCH_HANDLE_DROP", HATCH_HANDLE_DROP),
    ("CAB_HEADER_AT", CAB_HEADER_AT),
    ("CAB_HANDLE_OFF", CAB_HANDLE_OFF),
    ("CAB_VENT_SHARE", CAB_VENT_SHARE),
    ("SHACKLE_D", SHACKLE_D),
    ("GUARD_MID_AT", GUARD_MID_AT),
    ("LADDER_RUNG_D", LADDER_RUNG_D),
    ("LADDER_CLEAR", LADDER_CLEAR),
    ("CLIMB_ROOM_SHARE", CLIMB_ROOM_SHARE),
    ("LADDER_HANDHOLD_SHARE", LADDER_HANDHOLD_SHARE),
    ("ACCESS_SIDE", ACCESS_SIDE),
    ("QUARTER", QUARTER),
];

#[test]
fn the_compound_detail_is_the_pythons() {
    let c = py(COMPOUNDS);
    for (name, port) in SCALARS {
        bits(port, c.number(name, &[]).unwrap(), name);
    }
    for (name, port) in [("EPS", EPS), ("ALIGN_TOL", ALIGN_TOL)] {
        bits(port, c.number(name, &[]).unwrap(), name);
    }
    #[allow(clippy::cast_precision_loss)]
    let limit = CHUNK_LIMIT as f64;
    bits(limit, c.number("CHUNK_LIMIT", &[]).unwrap(), "CHUNK_LIMIT");
    let tuples: [(&str, &[f64]); 18] = [
        ("FENCE_FOOT", &FENCE_FOOT),
        ("GATE_KNUCKLE", &GATE_KNUCKLE),
        ("GATE_KNUCKLE_AT", &GATE_KNUCKLE_AT),
        ("GATE_LATCH", &GATE_LATCH),
        ("PLINTH_BRASS", &PLINTH_BRASS),
        ("HATCH_KNUCKLE", &HATCH_KNUCKLE),
        ("HATCH_KNUCKLE_AT", &HATCH_KNUCKLE_AT),
        ("HATCH_HANDLE", &HATCH_HANDLE),
        ("CAB_BASE", &CAB_BASE),
        ("CAB_SEAM", &CAB_SEAM),
        ("CAB_HANDLE", &CAB_HANDLE),
        ("CAB_ROOF", &CAB_ROOF),
        ("BASE_PLATE", &BASE_PLATE),
        ("BOLT", &BOLT),
        ("COLLAR", &COLLAR),
        ("CAP_BRASS", &CAP_BRASS),
        ("TRAY_CLAMP", &TRAY_CLAMP),
        ("GRATING", &GRATING),
    ];
    for (name, port) in tuples {
        let want = tuple(&c, name);
        assert_eq!(want.len(), port.len(), "{name}");
        for (k, (p, w)) in port.iter().zip(&want).enumerate() {
            bits(*p, *w, &format!("{name}[{k}]"));
        }
    }
    for (name, port) in [("KICK", &KICK), ("GUARD_POST", &GUARD_POST)] {
        assert_eq!(tuple(&c, name), port.to_vec(), "{name}");
    }
    let vent = tuple(&c, "CAB_VENT");
    assert_eq!(vent[0], f64::from(CAB_VENT_SLATS), "CAB_VENT[0]");
    assert_eq!(vent[1..], CAB_VENT, "CAB_VENT[1:]");
    assert_eq!(c.string("GATE_SOUND").unwrap(), GATE_SOUND);
    assert_eq!(c.string("CABINET_HAZE").unwrap(), CABINET_HAZE);
    c.expect("TOUCHING_BAR_PITCH", "FENCE_BAR_W").unwrap();
    bits(TOUCHING_BAR_PITCH, FENCE_BAR_W, "TOUCHING_BAR_PITCH");
    c.expect("CLIMB_ROOM", "AVATAR_H * CLIMB_ROOM_SHARE").unwrap();
    c.expect("LADDER_HANDHOLD", "AVATAR_H * LADDER_HANDHOLD_SHARE").unwrap();
    c.expect("AVATAR_H", &format!("context_plan.P[\"{AVATAR_H}\"]"))
        .unwrap();
    c.expect("WELL_GUARD_H", &format!("context_plan.P[\"{BALUSTRADE_H}\"]"))
        .unwrap();
}

#[test]
fn the_names_are_the_pythons() {
    let c = py(COMPOUNDS);
    let d = c.value("D", &[]).unwrap();
    for name in [
        part::PIECE,
        part::BRASS,
        part::KNUCKLE,
        part::HANDLE,
        part::POST,
        part::FOOT,
        part::RAIL,
        part::BAR,
        part::STILE,
        part::LATCH,
        part::BASE,
        part::SEAM,
        part::VENT,
        part::ROOF,
        part::PLATE,
        part::BOLT,
        part::COLLAR,
        part::CLAMP,
        part::SHACKLE,
        part::GRATING,
        part::KICK,
    ] {
        assert_eq!(d.entry(name).and_then(PyValue::as_str), Some(name), "D[{name}]");
    }
    assert_eq!(c.string("DETAIL_SEP").unwrap(), part::SEP);
    let subs = c.value("SUB", &[]).unwrap();
    let PyValue::Dict(entries) = &subs else { panic!("SUB") };
    let names: Vec<&str> = entries.iter().map(|(_, v)| v.as_str().unwrap()).collect();
    assert_eq!(names, model::COMPOUND_SUBS);
    for name in [
        sub::GROUND,
        sub::FENCE,
        sub::CABINETS,
        sub::PYLON,
        sub::LADDER,
        sub::GATE,
    ] {
        assert_eq!(subs.entry(name).and_then(PyValue::as_str), Some(name), "SUB[{name}]");
    }
    assert_eq!(c.string("HATCH_ID").unwrap(), format!("{}.%03d", source::RISER_HATCH));
    assert_eq!(
        c.string("WELL_GUARD_ID").unwrap(),
        format!("{}.%03d", source::RISER_GUARD)
    );
    let p = py(PRODUCTION);
    assert_eq!(p.string("GATE_ID").unwrap(), format!("{}.%03d", source::GATE));
    assert_eq!(p.string("RISER_ID").unwrap(), format!("{}.%03d", source::RISER));
}

/// `Role.<name>` in `seoul_production.py`.
fn role_of(src: &PySource, name: &str) -> String {
    match src.class_attr("Role", name).unwrap() {
        PyValue::Str(s) => s,
        other => panic!("Role.{name} is {other:?}"),
    }
}

#[test]
fn the_roles_shift_and_finishes_are_the_pythons() {
    let p = py(PRODUCTION);
    let names = [
        "PAD",
        "PLINTH",
        "FENCE",
        "COLUMN",
        "HORIZONTAL",
        "DIAGONAL",
        "CAP",
        "STILE",
        "RUNG",
        "PLATFORM",
        "GUARD",
        "TRAY",
        "ARRAY_HANGER",
        "ARRAY_SUSPENSION",
        "LINE_ARRAY",
        "PYLON_HEAD",
        "PYLON_LASER",
        "DISTRIBUTION",
        "NETWORK",
        "HAZE",
    ];
    let listed = format!("({})", names.map(|n| format!("Role.{n}")).join(", "));
    p.expect("PRODUCTION_ROLES", &listed).unwrap();
    for (name, port) in names.iter().zip(role::PRODUCTION_ROLES) {
        assert_eq!(role_of(&p, name), port, "Role.{name}");
    }
    for (name, port) in [
        ("STAGE", role::STAGE),
        ("SHAFT", role::SHAFT),
        ("CABLE_ROUTE", role::CABLE_ROUTE),
    ] {
        assert_eq!(role_of(&p, name), port, "Role.{name}");
    }
    p.expect(
        "CABINET_KIND",
        "{Role.DISTRIBUTION: \"Distribution\", Role.NETWORK: \"Network\", Role.HAZE: \"Haze\"}",
    )
    .unwrap();
    assert_eq!(role::CABINETS, [role::DISTRIBUTION, role::NETWORK, role::HAZE]);
    bits(
        COMPOUND_FIN_SHIFT,
        p.number("COMPOUND_FIN_SHIFT", &[]).unwrap(),
        "COMPOUND_FIN_SHIFT",
    );
    p.expect("COMPOUND_SHIFT_Y", "{3: -COMPOUND_FIN_SHIFT, 4: COMPOUND_FIN_SHIFT}")
        .unwrap();
    assert_eq!(COMPOUND_SHIFT_Y, [(3, -COMPOUND_FIN_SHIFT), (4, COMPOUND_FIN_SHIFT)]);
    for (name, port) in [
        ("GATE_CLEARANCE", GATE_CLEARANCE),
        ("POST_TOL", POST_TOL),
        ("FIT_TOL", FIT_TOL),
        ("L1_FLOOR_M", L1_FLOOR_M),
    ] {
        bits(port, p.number(name, &[]).unwrap(), name);
    }
    let finish: String = p
        .expr("FINISH")
        .unwrap()
        .chars()
        .filter(|c| !c.is_whitespace())
        .collect();
    for (material, entry) in [("fence", FENCE), ("technical", TECHNICAL), ("bronze", BRONZE)] {
        let item = format!("{material}=PALETTE+\"{entry}\"");
        assert!(finish.contains(&item), "FINISH lacks {item}");
    }
    let c = py(COMPOUNDS);
    c.expect(
        "MAT",
        "dict(concrete=\"concrete\", structural=\"structural\", steel=\"steel_light\", fence=\"fence\", \
         technical=\"technical\", bronze=\"bronze\")",
    )
    .unwrap();
}
