//! The stone spec's oracle: each tower's spec as the Python built it, from `seoul-towerkit`'s committed face query
//! dump ([`FACE_QUERY`], `seoul-towerkit/oracle/dump_face_query.py`: the spec as data, made inside
//! `seoul_face_cuts.placing(ctx)` as the roof reads it), against [`stone_spec`] built from that dump's placed form,
//! Production's committed dump of the rig's envelopes (`support::RIG_FIXTURE`) and the live Kit, field by field: the
//! bands, the collar, the zones, the evaluator's Kit values, and each proud solid's kind, heights and law (counts,
//! kinds and `k` exact; floats within [`ORACLE_TOL`]). The node's output on the repo is checked to be the same
//! function's (`support::build`). The face query dump stands on the portal before its lowering, so the housed
//! columns' pilasters' tops come from [`PORTAL`] (each where the dump holds the top that fixture names, with the
//! Python's lines and the Python-generated page rows it reads them from).
//!
//! `SEOUL_ORACLE_FACE_QUERY=<out.json>` (towerkit's variable) and `SEOUL_ORACLE_RIG_ENVELOPES=<out.json>`
//! (Production's) name full dumps to read instead of the committed ones.
//!
//! Hermetic: the dumps give the form and the rig, so the live inputs are the Kit and Plan paths the specs read
//! ([`INPUTS`]); this test's sidecar is `tests/fixtures/stone_spec.inputs` (`SEOUL_ORACLE_RECORD=1 cargo test -p
//! seoul-towers --test stone_spec` rewrites it after a new face query dump). Run with `-- --nocapture` for the counts.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::cmp::Ordering;
use std::path::Path;

use geom::Vec2;
use kit::Kit;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::stone::{FaceKit, ProudKind, ProudLaw, TowerStoneSpec};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::oracle::{self, OracleInput};
use seoul_towerkit::values::KIT_PATHS;
use seoul_towers::context::COLLAR_PROUD_PATH;
use seoul_towers::spec::stone_spec;
use seoul_towers::spec::values::{
    CAP_T_PATH, PILASTER_COVER_PATH, ROOF_STONE_PROJ_PATH, ROOF_STONE_T_PATH, ROOF_WRAP_PROJ_PATH, Z_DECK_BOT_PATH,
    Z_DECK_TOP_PATH, paths,
};
use seoul_towers::towers::ALL;
use serde_json::Value;
use support::repr as f;

/// `seoul-towerkit`'s committed face query dump (its oracle's fixture, sampled; the spec part is whole).
const FACE_QUERY: &str = concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../seoul-towerkit/tests/fixtures/face_query.json"
);
/// The pilasters' tops on the lowered portal, over the face query dump's (its `note` gives the evidence).
const PORTAL: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/stone_spec_portal.json");
/// The environment variable naming a face query dump to read instead of [`FACE_QUERY`] (towerkit's oracle's).
const FACE_QUERY_ENV: &str = "SEOUL_ORACLE_FACE_QUERY";
/// This test's sidecar's stem (`oracle::sidecar` adds `.inputs`): the dumps it reads are other crates' fixtures.
const SIDECAR_STEM: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/stone_spec");
/// The name in a STALE line.
const NAME: &str = "stone_spec";
/// Every Kit and Plan path the three specs read ([`paths`]; the test checks it holds them all).
const INPUTS: [OracleInput; 19] = [
    OracleInput::Kit(&KIT_PATHS[0]),
    OracleInput::Kit(&KIT_PATHS[1]),
    OracleInput::Kit(&KIT_PATHS[2]),
    OracleInput::Kit(&KIT_PATHS[3]),
    OracleInput::Kit(&KIT_PATHS[4]),
    OracleInput::Kit(&KIT_PATHS[5]),
    OracleInput::Kit(&KIT_PATHS[6]),
    OracleInput::Kit(&KIT_PATHS[7]),
    OracleInput::Kit(&KIT_PATHS[8]),
    OracleInput::Kit(&KIT_PATHS[9]),
    OracleInput::Kit(&COLLAR_PROUD_PATH),
    OracleInput::Kit(&ROOF_STONE_T_PATH),
    OracleInput::Kit(&ROOF_STONE_PROJ_PATH),
    OracleInput::Kit(&ROOF_WRAP_PROJ_PATH),
    OracleInput::Kit(&PILASTER_COVER_PATH),
    OracleInput::Kit(&CAP_T_PATH),
    OracleInput::Kit(&SEAM_W_PATH),
    OracleInput::Kit(&Z_DECK_BOT_PATH),
    OracleInput::Kit(&Z_DECK_TOP_PATH),
];
/// Coordinates agree this closely (the port spec, section 3a.6: `math.hypot` against libm may differ by an ulp).
const ORACLE_TOL: f64 = 1e-9;

fn point(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}

fn outline(v: &Value) -> Vec<Vec2> {
    v.as_array().unwrap().iter().map(point).collect()
}

fn outlines(v: &Value) -> Vec<Vec<Vec2>> {
    v.as_array().unwrap().iter().map(outline).collect()
}

fn floats(v: &Value) -> Vec<f64> {
    v.as_array().unwrap().iter().map(f).collect()
}

fn shape(v: &Value) -> Shape {
    let kinds = v["kinds"]
        .as_array()
        .unwrap()
        .iter()
        .map(|k| match k.as_str().unwrap() {
            "main" => FaceKind::Main,
            "chamfer" => FaceKind::Chamfer,
            other => panic!("a face kind {other}"),
        })
        .collect();
    Shape {
        points: outline(&v["points"]),
        kinds,
    }
}

/// The dump's placed form (the spec's form, its collar's heights from the spec's collar).
fn placed(t: &Value) -> PlacedForm {
    let form = &t["form"];
    let blocks = form["blocks"]
        .as_array()
        .unwrap()
        .iter()
        .map(|b| Block {
            bottom: shape(&b["bottom"]),
            top: shape(&b["top"]),
            z0: f(&b["z0"]),
            z1: f(&b["z1"]),
        })
        .collect();
    PlacedForm {
        centre: point(&form["centre"]),
        bearing_deg: f(&form["bearing_deg"]),
        blocks,
        collar: (f(&t["collar"][0]), f(&t["collar"][1])),
        collar_outline: outlines(&form["collar_outline"]),
    }
}

/// The floats compared, those bit-equal, the largest difference and the mismatches.
#[derive(Default)]
struct Diff {
    floats: usize,
    equal: usize,
    worst: f64,
    errors: Vec<String>,
}

impl Diff {
    fn exact<T: PartialEq + std::fmt::Debug>(&mut self, at: &str, want: T, got: T) -> bool {
        if want == got {
            return true;
        }
        self.errors.push(format!("{at}: want {want:?}, got {got:?}"));
        false
    }

    fn float(&mut self, at: &str, want: f64, got: f64) {
        self.floats += 1;
        if want.to_bits() == got.to_bits() {
            self.equal += 1;
            return;
        }
        let d = (want - got).abs();
        self.worst = self.worst.max(d);
        if !matches!(d.partial_cmp(&ORACLE_TOL), Some(Ordering::Less | Ordering::Equal)) {
            self.errors.push(format!("{at}: want {want:?}, got {got:?}"));
        }
    }

    fn list(&mut self, at: &str, want: &[f64], got: &[f64]) {
        if self.exact(&format!("{at} count"), want.len(), got.len()) {
            for (i, (w, g)) in want.iter().zip(got).enumerate() {
                self.float(&format!("{at}[{i}]"), *w, *g);
            }
        }
    }

    fn point(&mut self, at: &str, want: Vec2, got: Vec2) {
        self.float(&format!("{at}.x"), want.x, got.x);
        self.float(&format!("{at}.y"), want.y, got.y);
    }

    fn outlines(&mut self, at: &str, want: &[Vec<Vec2>], got: &[Vec<Vec2>]) {
        if !self.exact(&format!("{at} loops"), want.len(), got.len()) {
            return;
        }
        for (i, (w, g)) in want.iter().zip(got).enumerate() {
            if self.exact(&format!("{at} loop {i} vertices"), w.len(), g.len()) {
                for (j, (wp, gp)) in w.iter().zip(g).enumerate() {
                    self.point(&format!("{at} loop {i}[{j}]"), *wp, *gp);
                }
            }
        }
    }
}

fn kind(v: &Value) -> ProudKind {
    match v.as_str().unwrap() {
        "band" => ProudKind::Band,
        "fin" => ProudKind::Fin,
        "collar" => ProudKind::Collar,
        other => panic!("a proud kind {other}"),
    }
}

fn kit_matches(want: &Value, got: &FaceKit, diff: &mut Diff) {
    let pairs = [
        ("BAND_H", got.band_h),
        ("BAND_PROUD", got.band_proud),
        ("BAND_LIFT", got.band_lift),
        ("BAND_LIFT_RUN", got.band_lift_run),
        ("BAND_TIP", got.band_tip),
        ("GLASS_SET", got.glass_set),
        ("SLOT_W", got.slot_w),
        ("SET", got.set),
    ];
    for (name, value) in pairs {
        diff.float(&format!("kit {name}"), f(&want[name]), value);
    }
    diff.exact(
        "kit EAVE_SEGS",
        want["EAVE_SEGS"].as_u64(),
        Some(u64::from(got.eave_segs)),
    );
    diff.exact(
        "kit PIER_SLOTS",
        want["PIER_SLOTS"].as_u64(),
        Some(u64::from(got.pier_slots)),
    );
}

/// [`PORTAL`]'s tops put over the dump's proud solids that hold its `face_query` top; each entry must find its solid
/// at that top or at its own.
fn lower_to_portal(dump: &mut Value) {
    let portal: Value = serde_json::from_str(&std::fs::read_to_string(PORTAL).unwrap()).unwrap();
    for entry in portal["proud_z1"].as_array().unwrap() {
        let key = entry["tower"].as_str().unwrap();
        let tower = dump["towers"]
            .as_array_mut()
            .unwrap()
            .iter_mut()
            .find(|t| t["key"] == key)
            .unwrap_or_else(|| panic!("{PORTAL}: no tower {key} in the dump"));
        let i = usize::try_from(entry["proud"].as_u64().unwrap()).unwrap();
        let z1 = &mut tower["proud"][i]["z1"];
        if *z1 == entry["face_query"] {
            *z1 = entry["z1"].clone();
        }
        assert_eq!(*z1, entry["z1"], "{PORTAL}: {key} proud {i}'s top in the dump");
    }
}

/// The spec against the dump's (module doc).
fn compare(want: &Value, got: &TowerStoneSpec, diff: &mut Diff) {
    let t = got.key.key();
    diff.list(&format!("{t} bands"), &floats(&want["bands"]), &got.bands);
    let collar = got.collar.map(|(a, b)| vec![a, b]).unwrap_or_default();
    diff.list(&format!("{t} collar"), &floats(&want["collar"]), &collar);
    let zones = want["zones"].as_array().unwrap();
    if diff.exact(&format!("{t} zones"), zones.len(), got.zones.len()) {
        for (i, (w, g)) in zones.iter().zip(&got.zones).enumerate() {
            diff.float(&format!("{t} zone {i} z0"), f(&w["z0"]), g.z0);
            diff.float(&format!("{t} zone {i} z1"), f(&w["z1"]), g.z1);
            diff.exact(
                &format!("{t} zone {i} keep_every"),
                w["keep_every"].as_u64(),
                Some(u64::from(g.keep_every)),
            );
        }
    }
    let proud = want["proud"].as_array().unwrap();
    if !diff.exact(&format!("{t} proud solids"), proud.len(), got.proud.len()) {
        return;
    }
    for (i, (w, g)) in proud.iter().zip(&got.proud).enumerate() {
        let at = format!("{t} proud {i}");
        diff.exact(&format!("{at} kind"), kind(&w["kind"]), g.kind);
        diff.float(&format!("{at} z0"), f(&w["z0"]), g.z0);
        diff.float(&format!("{at} z1"), f(&w["z1"]), g.z1);
        match (&g.law, w["law"].get("fixed"), w["law"].get("needle_fin")) {
            (ProudLaw::Fixed(o), Some(fixed), None) => diff.outlines(&at, &outlines(fixed), o),
            (ProudLaw::NeedleFin { centre, bearing, k }, None, Some(fin)) => {
                diff.point(&format!("{at} centre"), point(&fin["centre"]), *centre);
                diff.float(&format!("{at} bearing"), f(&fin["bearing"]), *bearing);
                diff.exact(&format!("{at} k"), fin["k"].as_u64(), u64::try_from(*k).ok());
            }
            (law, _, _) => diff.errors.push(format!("{at}: law {law:?} against {}", w["law"])),
        }
    }
}

#[test]
fn every_path_a_spec_reads_is_an_input() {
    for t in ALL {
        for path in paths(t) {
            assert!(
                INPUTS
                    .iter()
                    .any(|i| matches!(i, OracleInput::Kit(p) if *p == path.as_slice())),
                "{t:?} reads {path:?}, which INPUTS lacks"
            );
        }
    }
}

#[test]
fn the_specs_match_the_python_base_spec() {
    let repo = support::repo();
    if !oracle::fresh(NAME, Path::new(SIDECAR_STEM), &repo, &INPUTS).unwrap() {
        return;
    }
    let mut dump: Value = serde_json::from_str(
        &std::fs::read_to_string(std::env::var(FACE_QUERY_ENV).unwrap_or_else(|_| FACE_QUERY.to_owned())).unwrap(),
    )
    .unwrap();
    lower_to_portal(&mut dump);
    let kit = Kit::load(&repo).unwrap();
    let rig = support::rig();
    let mut diff = Diff::default();
    let towers = dump["towers"].as_array().unwrap();
    assert_eq!(towers.len(), ALL.len(), "the dump's towers");
    for want in towers {
        let t = TowerKey::from_key(want["key"].as_str().unwrap()).unwrap();
        let got = stone_spec(t, &placed(want), &rig, &kit).unwrap();
        kit_matches(&dump["kit"], &got.kit, &mut diff);
        compare(want, &got, &mut diff);
    }
    println!(
        "stone_spec oracle: {} floats, {} bit-equal, largest difference {:e}",
        diff.floats, diff.equal, diff.worst
    );
    assert!(
        diff.errors.is_empty(),
        "{} mismatches:\n{}",
        diff.errors.len(),
        diff.errors.join("\n")
    );
}

#[test]
fn the_nodes_build_the_function_on_the_repo() {
    let built = support::build();
    let kit = Kit::load(&support::repo()).unwrap();
    let rig = support::rig();
    for t in ALL {
        let spec = &built.specs[&t];
        assert_eq!(spec, &stone_spec(t, &built.forms[&t], &rig, &kit).unwrap(), "{t:?}");
        println!(
            "{t:?}: {} bands, {} proud solids, {} zones",
            spec.bands.len(),
            spec.proud.len(),
            spec.zones.len()
        );
    }
}
