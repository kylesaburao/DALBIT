//! Drift (brief 62 rule 2): every Python constant ported for the towers' nodes (here and in seoul-core's `dims`)
//! against the Python's text today, so a Python change fails `cargo test` until the port follows. Dev-only: deleted
//! with the Python at the switch.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use pysource::{PySource, numbers, strings};
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::consts::{drum, seat, stadium, wall};
use seoul_towers::law::{gust, needle, skygate};
use seoul_towers::spec::{face, gust as gust_spec, needle_fins, skygate as skygate_spec, values};
use seoul_towers::towers::{TOWERS, pad};
use seoul_towers::{drum_line, joint, kit_form, place};

/// Where the Seoul Python lives, under the repo.
const CONTEXT_DIR: &str = "studio/context";

fn text(file: &str) -> PySource {
    PySource::load(&support::repo(), &format!("{CONTEXT_DIR}/{file}")).unwrap()
}

/// The single number `name` is given.
fn number(t: &PySource, name: &str) -> f64 {
    t.number(name, &[]).unwrap()
}

/// The expression `name` is given.
fn assigned(t: &PySource, name: &str) -> String {
    t.expr(name).unwrap()
}

#[test]
fn the_stadium_dims_match_the_python() {
    let t = text("seoul_stadium_dims.py");
    assert_eq!(number(&t, "RING_FACETS"), stadium::RING_FACETS as f64);
    for (name, v) in [
        ("RING_PHASE", stadium::RING_PHASE),
        ("BAY_DEG", stadium::BAY_DEG),
        ("GLAZING_R", stadium::GLAZING_R),
        ("GLAZING_T", stadium::GLAZING_T),
        ("FIN_R0", stadium::FIN_R0),
        ("FIN_R1", stadium::FIN_R1),
        ("FOOT_GLOW_W", stadium::FOOT_GLOW_W),
        ("FOOT_LIP_W", stadium::FOOT_LIP_W),
        ("DRUM_TOP", stadium::DRUM_TOP),
        ("EXIT_CLEAR", stadium::EXIT_CLEAR),
        ("OPENING_FRAME", stadium::OPENING_FRAME),
    ] {
        assert_eq!(number(&t, name), v, "{name}");
    }
    assert!(t.text().contains(&format!(
        "return {:?} + {:?} * (n - 1)",
        stadium::exit_deg(1),
        stadium::exit_deg(2) - stadium::exit_deg(1)
    )));
    assert!(assigned(&t, "EXITS").contains(&format!("range(1, {}))", stadium::EXIT_COUNT + 1)));
    assert!(t.text().contains("return FIN_R1 + FOOT_GLOW_W + FOOT_LIP_W"));
    let galleries = assigned(&t, "GALLERIES");
    let (names, degs) = (strings(&galleries), numbers(&galleries));
    for (i, g) in stadium::GALLERIES.iter().enumerate() {
        assert_eq!(
            (names[2 * i].as_str(), degs[i], names[2 * i + 1].as_str()),
            (g.key, g.deg, g.source)
        );
    }
    let arrival = assigned(&t, "ARRIVAL");
    assert_eq!(strings(&arrival), [stadium::ARRIVAL.key, stadium::ARRIVAL.source]);
    assert_eq!(numbers(&arrival), [stadium::ARRIVAL.deg]);
}

#[test]
fn the_drum_wall_and_roof_dims_match_the_python() {
    let d = text("seoul_stadium_drum.py");
    assert_eq!(number(&d, "FULL_TURN"), drum::FULL_TURN);
    assert_eq!(assigned(&d, "FACET_DEG"), "360.0 / dims.RING_FACETS");
    assert_eq!(assigned(&d, "HALF_FACET"), "math.radians(FACET_DEG / 2)");
    assert_eq!(assigned(&d, "R_OUT"), "dims.GLAZING_R + dims.GLAZING_T / 2");
    assert_eq!(assigned(&d, "PLINTH_APOTHEM"), "dims.outer_apothem()");
    assert_eq!(assigned(&d, "ARCH_FROM"), "dims.GALLERIES[2][0]");
    assert_eq!(assigned(&d, "ARCH_TO"), "dims.GALLERIES[1][0]");
    let w = text("seoul_stadium_wall_dims.py");
    assert_eq!(number(&w, "PIER_D"), wall::PIER_D);
    assert_eq!(assigned(&w, "PIER_PITCH_DEG"), "2 * dims.BAY_DEG");
    assert_eq!(assigned(&w, "PIER_PHASE_DEG"), "dims.RING_PHASE");
    assert_eq!(assigned(&w, "PIER_SHOE_MARGIN"), "rdims.SHOE_MARGIN / 2");
    assert_eq!(assigned(&w, "HALF_FACET"), "math.radians(dims.BAY_DEG / 2)");
    assert_eq!(
        assigned(&w, "COPLANAR_SET"),
        format!("sc.kit_detail({:?})", COPLANAR_SET_PATH[1])
    );
    assert_eq!(assigned(&w, "PIER_COUNT"), "round(FULL_TURN / PIER_PITCH_DEG)");
    assert_eq!(number(&w, "FULL_TURN"), wall::FULL_TURN);
    let r = text("seoul_roof_dims.py");
    assert_eq!(number(&r, "SHOE_MARGIN"), seat::SHOE_MARGIN);
}

#[test]
fn the_placement_values_match_the_python() {
    let dl = text("seoul_towers_drum_line.py");
    assert_eq!(number(&dl, "FULL_TURN"), drum_line::FULL_TURN);
    assert_eq!(number(&dl, "HALF_TURN"), drum_line::HALF_TURN);
    assert_eq!(number(&dl, "PARALLEL"), drum_line::PARALLEL);
    assert_eq!(number(&dl, "COLLINEAR"), drum_line::COLLINEAR);
    let f = text("seoul_towerkit_form.py");
    assert_eq!(number(&f, "CHAMFER_MAX"), kit_form::CHAMFER_MAX);
    assert_eq!(number(&f, "GRADE_Z"), kit_form::GRADE_Z);
    assert_eq!(number(&f, "PLACE_TOL"), place::PLACE_TOL);
    assert_eq!(number(&f, "PLACE_ROUNDS"), place::PLACE_ROUNDS as f64);
    assert_eq!(number(&f, "JOINT_LINE_CLEAR"), place::JOINT_LINE_CLEAR);
    assert_eq!(assigned(&f, "CHAMFER_OCTAGON"), "1 / (2 + math.sqrt(2))");
    let l = text("seoul_towers_loft.py");
    assert_eq!(number(&l, "ON_AXIS"), place::ON_AXIS);
    assert_eq!(number(&l, "PAD_SLIDE"), place::PAD_SLIDE);
    assert_eq!(number(&l, "PLACE_TOL"), joint::LOFT_PLACE_TOL);
    let pads = assigned(&l, "PADS");
    for row in &TOWERS {
        assert!(pads.contains(&format!("{}=\"{}\"", row.key.key(), pad(row.key).key())));
    }
    let v = text("seoul_towers_values.py");
    assert_eq!(number(&v, "FACADE_DIGITS"), f64::from(place::FACADE_DIGITS));
    assert_eq!(assigned(&v, "SET"), "2 * SEAM_W / 10");
    assert_eq!(assigned(&v, "LOBBY_TOP"), "CP[\"OWN\"][\"lobby_floors\"] * FLOOR");
    let towers = strings(&assigned(&v, "TOWERS"));
    for (i, row) in TOWERS.iter().enumerate() {
        let r = &towers[8 * i..8 * i + 8];
        assert_eq!(
            (r[0].as_str(), r[3].as_str(), r[4].as_str(), r[7].as_str()),
            (row.key.key(), row.name, row.mass, row.gallery)
        );
    }
    let j = text("seoul_towers_joint.py");
    assert_eq!(number(&j, "SYMMETRY_TOL"), joint::SYMMETRY_TOL);
    assert!(j.text().contains("abs_tol=TL.PLACE_TOL * 10)"));
    assert!(
        j.text()
            .contains("math.degrees((dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME) / dims.GLAZING_R)")
    );
    assert_eq!(assigned(&j, "TERRACE_Z"), "LOBBY_TOP");
}

#[test]
fn the_form_laws_match_the_python() {
    let s = text("seoul_tower_needle_spec.py");
    for (name, v) in [
        ("SHAFT_FOOT", needle::SHAFT_FOOT),
        ("SHAFT_TOP", needle::SHAFT_TOP),
        ("TOP_Z", needle::TOP_Z),
        ("CHAMFER_FOOT", needle::CHAMFER_FOOT),
        ("COLLAR_Z0", needle::COLLAR_Z0),
    ] {
        assert_eq!(number(&s, name), v, "{name}");
    }
    assert_eq!(assigned(&s, "CHAMFER_TOP"), "F.CHAMFER_OCTAGON");
    assert_eq!(assigned(&s, "COLLAR_TOP"), "SDIM.DRUM_TOP / M_PER_STUD");
    let courses = numbers(&assigned(&s, "COURSES"));
    let spans: Vec<(f64, f64)> = courses.chunks(4).map(|c| (c[0], c[1])).collect();
    assert_eq!(spans, needle::SPANS);
    let g = text("seoul_tower_gust.py");
    for (name, v) in [
        ("TOP_M", gust::TOP_M),
        ("CHAMFER", gust::CHAMFER),
        ("TURN_STEP", gust::TURN_STEP),
        ("TANGENT", gust::TANGENT),
        ("BLOCK1_TOP", gust::BLOCK1_TOP),
        ("BLOCK2_TOP", gust::BLOCK2_TOP),
        ("STREET", gust::STREET),
    ] {
        assert_eq!(number(&g, name), v, "{name}");
    }
    let sizes: Vec<f64> = gust::SIZES.iter().flat_map(|(w, d)| [*w, *d]).collect();
    assert_eq!(numbers(&assigned(&g, "SIZES")), sizes);
    assert_eq!(
        assigned(&g, "JUNCTION_Z0"),
        format!("_STREET + _P[{:?}]", gust::Z_DECK_BOT)
    );
    assert_eq!(assigned(&g, "COLLAR_TOP"), "_studs(dims.DRUM_TOP)");
    assert!(g.text().contains("JUNCTION_Z0, 2 * TURN_STEP)") && g.text().contains("_studs(TOP_M), 3 * TURN_STEP)"));
    let k = text("seoul_tower_skygate.py");
    for (name, v) in [
        ("BASE_W", skygate::BASE_W),
        ("BASE_D", skygate::BASE_D),
        ("BASE_TOP", skygate::BASE_TOP),
        ("SLAB_W", skygate::SLAB_W),
        ("SLAB_D", skygate::SLAB_D),
        ("SLAB_TOP", skygate::SLAB_TOP),
        ("OPENING_W", skygate::OPENING_W),
        ("LINTEL_FOOT", skygate::LINTEL_FOOT),
        ("CHAMFER", skygate::CHAMFER),
        ("QUARTER_TURN", skygate::QUARTER_TURN),
        ("HALF", skygate::HALF),
        ("STREET", skygate::STREET),
    ] {
        assert_eq!(number(&k, name), v, "{name}");
    }
    assert_eq!(assigned(&k, "TOP_M"), "GATE.TOP_M");
    assert_eq!(number(&text("seoul_towers_crown_gate.py"), "TOP_M"), skygate::TOP_M);
}

#[test]
fn the_stone_spec_values_match_the_python() {
    let s = text("seoul_tower_needle_spec.py");
    assert_eq!(number(&s, "FIN_DRUM"), needle_fins::FIN_DRUM as f64);
    assert_eq!(
        assigned(&s, "ROOF_STONE_Z"),
        "tuple(a[1] for a, b in zip(SPANS, SPANS[1:]) if a[1] < b[0])"
    );
    let g = text("seoul_tower_gust.py");
    let housed: Vec<f64> = gust_spec::HOUSED_COLUMNS.iter().map(|&n| f64::from(n)).collect();
    assert_eq!(numbers(&assigned(&g, "HOUSED_COLUMNS")), housed);
    assert_eq!(number(&g, "KEEP_EVERY"), f64::from(gust_spec::KEEP_EVERY));
    assert_eq!(assigned(&g, "_STREET"), "-TV.CP[\"GROUND_Z\"]");
    assert_eq!(
        assigned(&g, "JUNCTION_Z1"),
        format!("_STREET + _P[{:?}]", values::Z_DECK_TOP)
    );
    assert!(g.text().contains("- FQ.EPS   #"), "GUST's in_front steps FQ.EPS out");
    let k = text("seoul_tower_skygate.py");
    let housed: Vec<f64> = skygate_spec::HOUSED_COLUMNS.iter().map(|&n| f64::from(n)).collect();
    assert_eq!(numbers(&assigned(&k, "HOUSED_COLUMNS")), housed);
    assert!(
        k.text()
            .contains("BLOCK_BASE, BLOCK_SLAB, BLOCK_LEG_ARRIVAL, BLOCK_LEG_FAR, BLOCK_LINTEL = range(5)")
    );
    assert_eq!(
        (
            skygate_spec::BLOCK_BASE,
            skygate_spec::BLOCK_SLAB,
            skygate_spec::BLOCK_LINTEL
        ),
        (0, 1, 4)
    );
    assert_eq!(assigned(&k, "BANDED"), "(BLOCK_BASE, BLOCK_SLAB, BLOCK_LINTEL)");
    assert_eq!(assigned(&k, "FOOT_BANDED"), "(BLOCK_LINTEL,)");
    let r = text("seoul_production_rigtable.py");
    assert_eq!(
        strings(&assigned(&r, "RIG_ID")),
        [format!("{}.%s.%03d", face::RIG_SECTION)]
    );
    let p = text("seoul_production.py");
    assert!(p.text().contains(&format!("MEGACOLUMN = {:?}", face::MEGACOLUMN)));
}
