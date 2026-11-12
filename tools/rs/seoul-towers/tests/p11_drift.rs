//! Drift (brief 62 rule 2) for package P11's Towers tier: every Python constant `shoes` and `housed` port, against the
//! Python's text today. Dev-only: deleted with the Python at the switch.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::{PySource, PyValue, numbers, strings};
use seoul_towers::housed::{GUST_HOUSED, LAYOUT_EPS, NEEDLE_HOUSED, SKY_GATE_HOUSED, STREET_Z};
use seoul_towers::shoes::{FIT_TOL, GROUP, HOUSE_PREFIX, SEAT_FIT_TIMES, SQUARE_TOL, UNIT_EPS, shoe_id};

fn text(file: &str) -> PySource {
    PySource::load(&support::repo(), &format!("studio/context/{file}")).unwrap()
}

fn number(t: &PySource, name: &str) -> f64 {
    t.number(name, &[]).unwrap()
}

fn string(t: &PySource, name: &str) -> String {
    strings(&t.expr(name).unwrap()).remove(0)
}

#[test]
fn the_shoe_values_match_the_python() {
    let c = text("seoul_towers_roof_seat_checks.py");
    assert_eq!(number(&c, "FIT_TOL"), FIT_TOL);
    assert_eq!(number(&c, "SQUARE_TOL"), SQUARE_TOL);
    assert!(c.text().contains(&format!("<= FIT_TOL * {SEAT_FIT_TIMES:.0}\n")));
    let r = text("seoul_towers_rows.py");
    assert_eq!(number(&r, "UNIT_EPS"), UNIT_EPS);
    assert_eq!(string(&r, "HOUSE_PREFIX"), HOUSE_PREFIX);
    assert_eq!(string(&r, "GROUP"), GROUP);
    assert_eq!(number(&r, "HOUSE_DIGITS"), 3.0, "shoe_id writes three digits");
    assert!(
        r.text()
            .contains("return \"%s.%s.%s.%0*d\" % (HOUSE_PREFIX, GROUP, role, HOUSE_DIGITS, n)")
    );
    assert_eq!(shoe_id(1), "house.skyscrapers.roofseat_shoe.001");
}

#[test]
fn the_rig_rules_match_the_python() {
    let v = text("seoul_towers_venue_checks.py");
    assert_eq!(number(&v, "STREET_Z"), STREET_Z);
    let rules = v.expr("RIG_RULES").unwrap();
    assert!(rules.contains("NEEDLE: (RigRule(HOUSED, (_megacolumn(1), _megacolumn(2)), STREET_Z, None),)"));
    assert!(rules.contains("GUST: (RigRule(HOUSED, (_megacolumn(5), _megacolumn(6)), STREET_Z, None),)"));
    assert!(rules.contains("SKY_GATE: (RigRule(HOUSED, SG.HOUSED_IDS, STREET_Z, None),"));
    assert!(rules.contains("RigRule(EXPOSED, tuple(i for i, key in RT.EXPOSED.items()"));
    assert!(rules.contains("if key == RT.TOWER_SKY_GATE and i not in SG.HOUSED_IDS), None, None)),"));
    let rt = text("seoul_production_rigtable.py");
    let rig_id = string(&rt, "RIG_ID");
    let PyValue::Str(role) = text("seoul_production.py").class_attr("Role", "MEGACOLUMN").unwrap() else {
        panic!("Role.MEGACOLUMN isn't a string")
    };
    let id = |n: u32| rig_id.replace("%s", &role).replace("%03d", &format!("{n:03}"));
    assert_eq!(NEEDLE_HOUSED, [id(1), id(2)]);
    assert_eq!(GUST_HOUSED, [id(5), id(6)]);
    let sg = text("seoul_tower_skygate.py");
    let housed: Vec<String> = numbers(&sg.expr("HOUSED_COLUMNS").unwrap())
        .into_iter()
        .map(|n| id(n as u32))
        .collect();
    assert_eq!(SKY_GATE_HOUSED.to_vec(), housed);
    assert_eq!(
        sg.expr("HOUSED_IDS").unwrap(),
        "tuple(RT.RIG_ID % (RT.Role.MEGACOLUMN, n) for n in HOUSED_COLUMNS)"
    );
    assert_eq!(number(&text("seoul_towers_layout.py"), "EPS"), LAYOUT_EPS);
}
