//! `detail.rs` held to its Python text, so a Python edit fails `cargo test` until the port follows: every rig detail
//! literal against its line, `COLUMN_PROUD`, `FOOT_REACH` and `FOOT_H` as the Python's `max` expressions evaluated on
//! the port's literals, the archive role names against `seoul_production.Role`, the envelope roles against
//! `ENVELOPE_*`, and the decisions (`SIZE_YX_ROLES`, `DROPPED_BEAMS`, `EXPOSED`) against their expressions with
//! `RIG_ID` and the roles they name.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use pysource::{Binding, PySource, PyValue};
use seoul_core::consts::towers::white_finish;
use seoul_core::facts::rig::RigRole;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::names::{FINISH_KIT, FINISH_PALETTE};
use seoul_production::detail::{
    ANCHOR_NUT_D, ANCHOR_NUT_H, ANCHOR_PROUD, BASE_PLATE_MARGIN, BASE_PLATE_T, CAP_OVERHANG, CAP_T, COLUMN_PROUD,
    DROPPED_BEAMS, EXPOSED, FLANGE_OUT, FLANGE_T, FOOT_H, FOOT_REACH, HEAD_TOL, LIT_W, PRECISION, ROLE_COLLECTOR,
    ROLE_FOOTING, ROLE_MEGACOLUMN, SIZE_YX_ROLES, SPLICE_BOLT_L, SPLICE_T, STIFF_H, STIFF_OUT, STREET_Z,
};
use seoul_production::frame::beam::{WEB_STIFF_END_CLEAR, WEB_STIFF_PITCH, WEB_STIFF_T};
use seoul_production::frame::column::{
    ANCHOR_D, QUARTER_TURN, SPLICE_BOLT_ALONG, SPLICE_BOLT_D, SPLICE_BOLT_UP, SPLICE_H, SPLICE_PITCH, SPLICE_TOP_CLEAR,
    STIFF_SPREAD, STIFF_T,
};
use seoul_production::frame::{CONCRETE, STEEL_LIGHT, STRUCTURAL};
use seoul_production::portal::RETURN_COLUMN;

/// The Python files.
const PRODUCTION: &str = "studio/context/seoul_production.py";
const RIGTABLE: &str = "studio/context/seoul_production_rigtable.py";
const RIG: &str = "studio/context/seoul_production_rig.py";
/// The class holding the archive role names.
const ROLE_CLASS: &str = "Role";

fn py(file: &str) -> PySource {
    PySource::load(&Path::new(env!("CARGO_MANIFEST_DIR")).join("../../.."), file).unwrap()
}

fn bits(a: f64, b: f64, what: &str) {
    assert_eq!(a.to_bits(), b.to_bits(), "{what}: port {a:?}, Python {b:?}");
}

/// The rig detail's literals, by Python name.
const LITERALS: [(&str, f64); 16] = [
    ("STREET_Z", STREET_Z),
    ("BASE_PLATE_MARGIN", BASE_PLATE_MARGIN),
    ("BASE_PLATE_T", BASE_PLATE_T),
    ("ANCHOR_PROUD", ANCHOR_PROUD),
    ("ANCHOR_NUT_D", ANCHOR_NUT_D),
    ("ANCHOR_NUT_H", ANCHOR_NUT_H),
    ("STIFF_OUT", STIFF_OUT),
    ("STIFF_H", STIFF_H),
    ("SPLICE_T", SPLICE_T),
    ("SPLICE_BOLT_L", SPLICE_BOLT_L),
    ("CAP_OVERHANG", CAP_OVERHANG),
    ("CAP_T", CAP_T),
    ("HEAD_TOL", HEAD_TOL),
    ("LIT_W", LIT_W),
    ("FLANGE_OUT", FLANGE_OUT),
    ("FLANGE_T", FLANGE_T),
];

/// The frame's column and beam detail beyond `detail.rs`, by Python name.
const FRAME_LITERALS: [(&str, f64); 14] = [
    ("ANCHOR_D", ANCHOR_D),
    ("STIFF_T", STIFF_T),
    ("STIFF_SPREAD", STIFF_SPREAD),
    ("SPLICE_PITCH", SPLICE_PITCH),
    ("SPLICE_H", SPLICE_H),
    ("SPLICE_TOP_CLEAR", SPLICE_TOP_CLEAR),
    ("SPLICE_BOLT_D", SPLICE_BOLT_D),
    ("SPLICE_BOLT_ALONG", SPLICE_BOLT_ALONG),
    ("SPLICE_BOLT_UP", SPLICE_BOLT_UP),
    ("QUARTER_TURN", QUARTER_TURN),
    ("WEB_STIFF_PITCH", WEB_STIFF_PITCH),
    ("WEB_STIFF_T", WEB_STIFF_T),
    ("WEB_STIFF_END_CLEAR", WEB_STIFF_END_CLEAR),
    ("CAP_T", CAP_T),
];

/// The squeezed text of an expression.
fn squeeze(text: &str) -> String {
    text.chars().filter(|c| !c.is_whitespace()).collect()
}

#[test]
fn the_frame_detail_and_finishes_are_the_pythons() {
    let rig = py(RIG);
    for (name, port) in FRAME_LITERALS {
        bits(port, rig.number(name, &[]).unwrap(), name);
    }
    let production = py(PRODUCTION);
    assert_eq!(production.string("PALETTE").unwrap(), FINISH_PALETTE);
    let finish = squeeze(&production.expr("FINISH").unwrap());
    for (material, entry) in [
        ("concrete", CONCRETE),
        ("structural", STRUCTURAL),
        ("steel_light", STEEL_LIGHT),
    ] {
        let item = format!("{material}=PALETTE+\"{entry}\"");
        assert!(finish.contains(&item), "FINISH lacks {item}");
    }
    assert_eq!(production.string("KIT").unwrap(), FINISH_KIT);
    let white = white_finish();
    let item = format!("tower_white=KIT+\"{}\"", white.strip_prefix(FINISH_KIT).unwrap());
    assert!(finish.contains(&item), "FINISH lacks {item}");
    let table = py(RIGTABLE);
    table.expect("RETURN_COLUMN", "RIG_ID % (Role.MEGACOLUMN, 3)").unwrap();
    assert_eq!(
        RETURN_COLUMN,
        rig_id(&table.string("RIG_ID").unwrap(), ROLE_MEGACOLUMN, 3)
    );
}

#[test]
fn the_rig_detail_is_the_pythons() {
    let rig = py(RIG);
    for (name, port) in LITERALS {
        bits(port, rig.number(name, &[]).unwrap(), name);
    }
    let bound: Vec<Binding<'_>> = LITERALS.iter().map(|&(name, value)| Binding { name, value }).collect();
    bits(
        COLUMN_PROUD,
        rig.number("COLUMN_PROUD", &bound).unwrap(),
        "COLUMN_PROUD",
    );
    bits(FOOT_REACH, rig.number("FOOT_REACH", &bound).unwrap(), "FOOT_REACH");
    bits(FOOT_H, rig.number("FOOT_H", &bound).unwrap(), "FOOT_H");
    for (name, role) in [
        ("ENVELOPE_FOOTING", RigRole::Footing),
        ("ENVELOPE_COLUMN", RigRole::Column),
        ("ENVELOPE_COLUMN_FOOT", RigRole::ColumnFoot),
        ("ENVELOPE_BEAM", RigRole::CollectingBeam),
    ] {
        assert_eq!(rig.string(name).unwrap(), role.name(), "{name}");
    }
}

/// `RIG_ID % (role, n)`: `"rigging.%s.%03d"`'s two fields filled as Python's `%` fills them.
fn rig_id(pattern: &str, role: &str, n: u32) -> String {
    pattern.replacen("%s", role, 1).replacen("%03d", &format!("{n:03}"), 1)
}

fn role(src: &PySource, name: &str) -> String {
    match src.class_attr(ROLE_CLASS, name).unwrap() {
        PyValue::Str(s) => s,
        other => panic!("Role.{name} is {other:?}"),
    }
}

#[test]
fn the_names_and_decisions_are_the_pythons() {
    let (production, table) = (py(PRODUCTION), py(RIGTABLE));
    bits(
        f64::from(PRECISION),
        production.number("PRECISION", &[]).unwrap(),
        "PRECISION",
    );
    assert_eq!(ROLE_FOOTING, role(&production, "FOOTING"));
    assert_eq!(ROLE_MEGACOLUMN, role(&production, "MEGACOLUMN"));
    assert_eq!(ROLE_COLLECTOR, role(&production, "COLLECTOR"));
    production
        .expect("SIZE_YX_ROLES", "frozenset((Role.PAD, Role.PLINTH))")
        .unwrap();
    assert_eq!(SIZE_YX_ROLES, [role(&production, "PAD"), role(&production, "PLINTH")]);
    let pattern = table.string("RIG_ID").unwrap();
    table
        .expect(
            "DROPPED_BEAMS",
            "frozenset(RIG_ID % (Role.COLLECTOR, n) for n in (1, 3))",
        )
        .unwrap();
    assert_eq!(DROPPED_BEAMS, [1, 3].map(|n| rig_id(&pattern, ROLE_COLLECTOR, n)));
    assert_eq!(table.string("TOWER_SKY_GATE").unwrap(), TowerKey::SkyGate.key());
    table
        .expect(
            "EXPOSED",
            "{RIG_ID % (Role.MEGACOLUMN, 3): TOWER_SKY_GATE, RIG_ID % (Role.COLLECTOR, 2): TOWER_SKY_GATE}",
        )
        .unwrap();
    let want = [
        (rig_id(&pattern, ROLE_MEGACOLUMN, 3), TowerKey::SkyGate),
        (rig_id(&pattern, ROLE_COLLECTOR, 2), TowerKey::SkyGate),
    ];
    assert_eq!(EXPOSED.map(|(id, k)| (id.to_owned(), k)), want);
}
