//! The oracle: the Python's forms and joints (`oracle/dump_form_joints.py`'s JSON, named by `SEOUL_ORACLE_FORM_JOINTS`)
//! against the nodes' outputs, every field: the committed dump (`tests/fixtures/form_joints.json`), or a new one,
//! `SEOUL_ORACLE_FORM_JOINTS=<out.json> cargo test -p seoul-towers --test oracle -- --nocapture`.
//!
//! The rules (the port spec's section 3a item 6 and 3b item 6): counts, kinds, keys and names exact; every float is
//! expected bit-equal, and one that isn't is a WARN line. A WARN passes within [`SPEC_FLOAT_TOL`] (the spec's 1e-9
//! for coordinates: `math.hypot` against libm may differ by an ulp), except a tower's centre and bearing, which pass
//! within `PLACE_TOL` (`seoul_towerkit_form.py`, where the bisection stops). Only when a tower's placement itself
//! differs do its form and joint floats inherit `PLACE_TOL`. The test prints the floats compared, the WARN count and
//! the largest difference: read them with `--nocapture`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::cell::RefCell;
use std::path::Path;

use datum::Item;
use geom::Vec2;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, SEAM_W_PATH};
use seoul_core::facts::form::{FaceKind, PlacedForm, Shape};
use seoul_core::facts::joint::JointRecord;
use seoul_core::oracle::{self, OracleInput};
use seoul_towers::context::COLLAR_PROUD_PATH;
use seoul_towers::drum_line::{outer_line, seam_line};
use seoul_towers::joint_line::joint_line;
use seoul_towers::law::gust::Z_DECK_BOT;
use seoul_towers::place::{PLACE_TOL, archive_centre};
use seoul_towers::towers::{ALL, TOWERS};
use serde_json::Value;

/// The port spec's tolerance on coordinates (sections 3a.6 and 3b.6: "coordinates within 1e-9", "floats within
/// 1e-9"): not a Python constant; the spec sets it for the oracle.
const SPEC_FLOAT_TOL: f64 = 1e-9;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ORACLE_VAR: &str = "SEOUL_ORACLE_FORM_JOINTS";
/// The committed dump (`oracle/dump_form_joints.py`'s output, whole).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/form_joints.json");
/// The fixture's name in a STALE line.
const NAME: &str = "form_joints";
/// The repo inputs the test reads (`TowerContext::load`'s: the frames' and the lobby's datum items, Plan's
/// `Z_DECK_BOT`, Kit's three values and each tower's pad mass): the sidecar (`tests/fixtures/form_joints.inputs`)
/// holds their fingerprint at the dump.
const INPUTS: [OracleInput; 12] = [
    OracleInput::Datum(Item::GroundZ),
    OracleInput::Datum(Item::MPerStud),
    OracleInput::Datum(Item::FallZ),
    OracleInput::Datum(Item::Own),
    OracleInput::Datum(Item::OwnTowerFloor),
    OracleInput::Plan(Z_DECK_BOT),
    OracleInput::Kit(&COLLAR_PROUD_PATH),
    OracleInput::Kit(&SEAM_W_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Object(TOWERS[0].mass),
    OracleInput::Object(TOWERS[1].mass),
    OracleInput::Object(TOWERS[2].mass),
];

/// Counts and the largest difference over the floats compared.
#[derive(Default)]
struct Tally {
    floats: usize,
    warns: usize,
    worst: f64,
    /// The tolerance a WARN passes within now.
    tol: f64,
}

thread_local! {
    static TALLY: RefCell<Tally> = RefCell::new(Tally::default());
}

fn num(v: &Value, what: &str) -> f64 {
    v.as_f64().unwrap_or_else(|| panic!("{what}: {v} isn't a number"))
}

/// Sets the tolerance the next WARNs pass within.
fn tolerate(tol: f64) {
    TALLY.with(|t| t.borrow_mut().tol = tol);
}

/// A float: bit-equal, or a WARN within the current tolerance. Returns whether it was bit-equal.
fn float(got: f64, want: &Value, what: &str) -> bool {
    let want = num(want, what);
    TALLY.with(|t| {
        let mut t = t.borrow_mut();
        t.floats += 1;
        if got.to_bits() == want.to_bits() {
            return true;
        }
        let d = (got - want).abs();
        t.warns += 1;
        t.worst = t.worst.max(d);
        println!("WARN {what}: Rust {got:?}, Python {want:?} (differ by {d:e})");
        assert!(d <= t.tol, "{what}: Rust {got:?}, Python {want:?}, past {:e}", t.tol);
        false
    })
}

fn point(got: Vec2, want: &Value, what: &str) -> bool {
    let w = want.as_array().unwrap_or_else(|| panic!("{what}: not a point"));
    assert_eq!(w.len(), 2, "{what}: a point has two numbers");
    let x = float(got.x, &w[0], &format!("{what}.x"));
    float(got.y, &w[1], &format!("{what}.y")) && x
}

fn points(got: &[Vec2], want: &Value, what: &str) {
    let w = want.as_array().unwrap_or_else(|| panic!("{what}: not a list"));
    assert_eq!(got.len(), w.len(), "{what}: point count");
    for (i, (g, w)) in got.iter().zip(w).enumerate() {
        point(*g, w, &format!("{what}[{i}]"));
    }
}

fn kind_name(k: FaceKind) -> &'static str {
    match k {
        FaceKind::Main => "main",
        FaceKind::Chamfer => "chamfer",
    }
}

fn shape(got: &Shape, want: &Value, what: &str) {
    points(&got.points, &want["points"], &format!("{what}.points"));
    let kinds: Vec<&str> = got.kinds.iter().map(|k| kind_name(*k)).collect();
    let want_kinds: Vec<&str> = want["kinds"]
        .as_array()
        .unwrap()
        .iter()
        .map(|k| k.as_str().unwrap())
        .collect();
    assert_eq!(kinds, want_kinds, "{what}.kinds");
}

/// The placed form; its placement within `PLACE_TOL`, the rest within [`SPEC_FLOAT_TOL`] when the placement is
/// bit-equal (else `PLACE_TOL`, which the tower's joint keeps too).
fn form(got: &PlacedForm, want: &Value, what: &str) {
    tolerate(PLACE_TOL);
    let centre = point(got.centre, &want["centre"], &format!("{what}.centre"));
    let bearing = float(got.bearing_deg, &want["bearing"], &format!("{what}.bearing"));
    tolerate(if centre && bearing { SPEC_FLOAT_TOL } else { PLACE_TOL });
    let blocks = want["form"]["blocks"].as_array().unwrap();
    assert_eq!(got.blocks.len(), blocks.len(), "{what}: block count");
    for (i, (g, w)) in got.blocks.iter().zip(blocks).enumerate() {
        shape(&g.bottom, &w["bottom"], &format!("{what}.blocks[{i}].bottom"));
        shape(&g.top, &w["top"], &format!("{what}.blocks[{i}].top"));
        float(g.z0, &w["z0"], &format!("{what}.blocks[{i}].z0"));
        float(g.z1, &w["z1"], &format!("{what}.blocks[{i}].z1"));
    }
    float(got.collar.0, &want["collar"][0], &format!("{what}.collar.z0"));
    float(got.collar.1, &want["collar"][1], &format!("{what}.collar.z1"));
    let outlines = want["collar_outline"].as_array().unwrap();
    assert_eq!(got.collar_outline.len(), outlines.len(), "{what}: collar outline count");
    for (i, (g, w)) in got.collar_outline.iter().zip(outlines).enumerate() {
        points(g, w, &format!("{what}.collar_outline[{i}]"));
    }
    assert_eq!(
        want["spec_form_equal"], true,
        "{what}: the spec's form is the module's form"
    );
    assert_eq!(
        want["spec_collar_equal"], true,
        "{what}: the spec's collar is the module's collar"
    );
}

/// A joint record against the dump's (also seoul-stadium's oracle reads this shape).
fn record(got: &JointRecord, want: &Value, what: &str) {
    assert_eq!(want["key"], got.key.key(), "{what}.key");
    assert_eq!(want["name"], got.name.as_str(), "{what}.name");
    point(got.centre, &want["centre"], &format!("{what}.centre"));
    points(&got.face, &want["face"], &format!("{what}.face"));
    float(
        got.opening.half_deg,
        &want["opening"]["half_deg"],
        &format!("{what}.opening.half_deg"),
    );
    points(
        &got.opening.edges,
        &want["opening"]["edges"],
        &format!("{what}.opening.edges"),
    );
    float(
        got.opening.width,
        &want["opening"]["width"],
        &format!("{what}.opening.width"),
    );
    points(&got.seam, &want["seam"], &format!("{what}.seam"));
    points(&got.crescent, &want["crescent"], &format!("{what}.crescent"));
    float(got.gaps[0], &want["gaps"][0], &format!("{what}.gaps[0]"));
    float(got.gaps[1], &want["gaps"][1], &format!("{what}.gaps[1]"));
    points(
        &got.ring.outline,
        &want["ring"]["outline"],
        &format!("{what}.ring.outline"),
    );
    float(got.ring.top_z, &want["ring"]["top_z"], &format!("{what}.ring.top_z"));
    float(got.terrace.z, &want["terrace"]["z"], &format!("{what}.terrace.z"));
    assert_eq!(
        want["terrace"]["keys"],
        serde_json::json!(["z"]),
        "{what}: a kit tower's terrace has z alone"
    );
    match (got.arch, &want["arch"]) {
        (None, Value::Null) => {}
        (Some(p), w @ Value::Array(_)) => {
            point(p, w, &format!("{what}.arch"));
        }
        (g, w) => panic!("{what}.arch: Rust {g:?}, Python {w}"),
    }
}

#[test]
fn the_forms_and_joints_match_the_python() {
    let path = std::env::var(ORACLE_VAR).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), &support::repo(), &INPUTS).unwrap() {
        return;
    }
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    println!("oracle: {path}, {}", dump["python"]);
    let built = support::build();
    let cx = &built.cx;
    let ctx = cx.frame;
    let values = &dump["values"];
    tolerate(SPEC_FLOAT_TOL);
    point(ctx.root.plan(), &values["root"], "root");
    float(ctx.m_per_stud, &values["m_per_stud"], "m_per_stud");
    float(cx.ground_z.value, &values["ground_z"], "ground_z");
    float(cx.collar_proud.value, &values["collar_proud"], "COLLAR_PROUD");
    float(seoul_core::consts::seat::set(cx.seam_w.value), &values["set"], "SET");
    float(cx.coplanar_set.value, &values["coplanar_set"], "COPLANAR_SET");
    float(cx.lobby_top.value, &values["lobby_top"], "LOBBY_TOP");
    points(
        &joint_line(&ctx, cx.coplanar_set.value).points,
        &values["joint_line"],
        "joint_line",
    );
    points(&seam_line(&ctx), &values["seam"], "seam_line");
    points(&outer_line(&ctx), &values["outer_line"], "outer_line");
    float(cx.law_context().arrival_dir_deg, &values["arrival_dir"], "arrival_dir");
    for key in ALL {
        let name = key.key();
        let want = &dump["towers"][name];
        tolerate(SPEC_FLOAT_TOL);
        let pad = archive_centre(&ctx, &cx.pad(key).unwrap().base_m).unwrap();
        point(pad, &want["pad"], &format!("{name}.pad"));
        float(
            seoul_towers::drum_line::angle_of(&ctx, pad),
            &want["pad_bearing"],
            &format!("{name}.pad_bearing"),
        );
        form(&built.forms[&key], want, name);
        record(&built.joints[&key], &dump["joints"][name], &format!("joint.{name}"));
    }
    TALLY.with(|t| {
        let t = t.borrow();
        println!(
            "oracle: {} floats, {} WARN (not bit-equal), largest difference {:e}",
            t.floats, t.warns, t.worst
        );
    });
}
