//! The Python oracle: `oracle/dump_face_query.py`'s dump (the path in `SEOUL_ORACLE_FACE_QUERY`) against the crate.
//! Each tower's spec is built from the dump, then every height's face section, stone, edge stone and fins, and the
//! shadows, are compared: counts, kinds, depths, places, exposed faces and the loop `stone_at` chose exactly,
//! coordinates within [`ORACLE_TOL`]. It reads the committed subset ([`FIXTURE`]), or a full dump:
//! `SEOUL_ORACLE_FACE_QUERY=<out.json> cargo test -p seoul-towerkit --test oracle`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::Vec2;
use kit::Kit;
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::stone::{FaceKit, Proud, ProudKind, ProudLaw, TowerStoneSpec, Zone};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::oracle::{self, OracleInput};
use seoul_towerkit::law::outlines;
use seoul_towerkit::values::KIT_PATHS;
use seoul_towerkit::{KitFins, edge_stone_at, face_kit, face_section, nearest_loop, stone_at};
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_FACE_QUERY";
/// The committed subset of the dump: `oracle/sample_face_query.py`'s, which keeps, per tower, every `EVERY`-th query
/// height and every `EVERY`-th sample of each proud solid, counted from the first and always with the last, and
/// everything else whole (the full dump is about 19 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/face_query.json");
/// The fixture's name in a STALE line.
const NAME: &str = "face_query";
/// The repo inputs the test reads (`face_kit`'s Kit paths; the towers' specs are the dump's): the sidecar
/// (`tests/fixtures/face_query.inputs`) holds their fingerprint at the dump.
const INPUTS: [OracleInput; 10] = [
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
];
/// Coordinates agree this closely (the port spec, section 3a.6: `math.hypot` against libm may differ by an ulp).
const ORACLE_TOL: f64 = 1e-9;
/// The most mismatches printed.
const SHOWN: usize = 40;

fn f(v: &Value) -> f64 {
    v.as_str()
        .expect("a float as its repr string")
        .parse()
        .expect("a float")
}

fn point(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}

fn outline(v: &Value) -> Vec<Vec2> {
    v.as_array().expect("an outline").iter().map(point).collect()
}

fn outlines_of(v: &Value) -> Vec<Vec<Vec2>> {
    v.as_array().expect("outlines").iter().map(outline).collect()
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

fn proud_kind(v: &Value) -> ProudKind {
    match v.as_str().unwrap() {
        "band" => ProudKind::Band,
        "fin" => ProudKind::Fin,
        "collar" => ProudKind::Collar,
        other => panic!("a proud kind {other}"),
    }
}

fn spec_of(t: &Value, kit: FaceKit) -> TowerStoneSpec {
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
    let pair = |v: &Value| (f(&v[0]), f(&v[1]));
    let proud = t["proud"]
        .as_array()
        .unwrap()
        .iter()
        .map(|p| {
            let law = &p["law"];
            let law = if law.get("fixed").is_some() {
                ProudLaw::Fixed(outlines_of(&law["fixed"]))
            } else {
                let n = &law["needle_fin"];
                ProudLaw::NeedleFin {
                    centre: point(&n["centre"]),
                    bearing: f(&n["bearing"]),
                    k: usize::try_from(n["k"].as_u64().unwrap()).unwrap(),
                }
            };
            Proud {
                kind: proud_kind(&p["kind"]),
                z0: f(&p["z0"]),
                z1: f(&p["z1"]),
                law,
            }
        })
        .collect();
    let zones = t["zones"]
        .as_array()
        .unwrap()
        .iter()
        .map(|z| Zone {
            z0: f(&z["z0"]),
            z1: f(&z["z1"]),
            keep_every: u32::try_from(z["keep_every"].as_u64().unwrap()).unwrap(),
        })
        .collect();
    let collar = if t["collar"].is_null() {
        None
    } else {
        Some(pair(&t["collar"]))
    };
    TowerStoneSpec {
        key: TowerKey::from_key(t["key"].as_str().unwrap()).unwrap(),
        form: PlacedForm {
            centre: point(&form["centre"]),
            bearing_deg: f(&form["bearing_deg"]),
            blocks,
            collar: collar.unwrap_or((0.0, 0.0)),
            collar_outline: outlines_of(&form["collar_outline"]),
        },
        bands: t["bands"].as_array().unwrap().iter().map(f).collect(),
        collar,
        proud,
        zones,
        kit,
    }
}

/// The mismatches found, by place.
#[derive(Default)]
struct Diff(Vec<String>);

impl Diff {
    fn exact<T: PartialEq + std::fmt::Debug>(&mut self, at: &str, want: T, got: T) -> bool {
        if want == got {
            return true;
        }
        self.0.push(format!("{at}: want {want:?}, got {got:?}"));
        false
    }

    fn point(&mut self, at: &str, want: Vec2, got: Vec2) {
        if (want.x - got.x).abs() > ORACLE_TOL || (want.y - got.y).abs() > ORACLE_TOL {
            self.0.push(format!(
                "{at}: want ({}, {}), got ({}, {})",
                want.x, want.y, got.x, got.y
            ));
        }
    }

    fn outline(&mut self, at: &str, want: &[Vec2], got: &[Vec2]) {
        if self.exact(&format!("{at} vertices"), want.len(), got.len()) {
            for (i, (w, g)) in want.iter().zip(got).enumerate() {
                self.point(&format!("{at}[{i}]"), *w, *g);
            }
        }
    }

    fn outlines(&mut self, at: &str, want: &[Vec<Vec2>], got: &[Vec<Vec2>]) {
        if self.exact(&format!("{at} loops"), want.len(), got.len()) {
            for (i, (w, g)) in want.iter().zip(got).enumerate() {
                self.outline(&format!("{at} loop {i}"), w, g);
            }
        }
    }

    /// Both errors, or neither; true when both answered.
    fn answered<T>(&mut self, at: &str, want: &Value, got: &seoul_towerkit::Result<T>) -> bool {
        match (want.get("error"), got) {
            (Some(_), Err(_)) => false,
            (None, Ok(_)) => true,
            (w, g) => {
                let g = g.as_ref().err().map(ToString::to_string);
                self.0.push(format!("{at}: want error {w:?}, got error {g:?}"));
                false
            }
        }
    }
}

fn kit_matches(dump: &Value, fk: &FaceKit, diff: &mut Diff) {
    let k = &dump["kit"];
    let n = |name: &str| f(&k[name]);
    let c = |name: &str| u32::try_from(k[name].as_u64().unwrap()).unwrap();
    diff.exact(
        "kit",
        (n("BAND_H"), n("BAND_PROUD"), n("BAND_LIFT")),
        (fk.band_h, fk.band_proud, fk.band_lift),
    );
    diff.exact(
        "kit",
        (n("BAND_LIFT_RUN"), n("BAND_TIP"), c("EAVE_SEGS")),
        (fk.band_lift_run, fk.band_tip, fk.eave_segs),
    );
    diff.exact(
        "kit",
        (n("GLASS_SET"), c("PIER_SLOTS"), n("SLOT_W"), n("SET")),
        (fk.glass_set, fk.pier_slots, fk.slot_w, fk.set),
    );
}

fn query(spec: &TowerStoneSpec, root: Vec2, q: &Value, diff: &mut Diff) {
    let z = f(&q["z"]);
    let at = format!("{} z {z:?}", spec.key.key());
    let face = face_section(spec, z);
    if diff.answered(&format!("{at} face"), &q["face"], &face) {
        let (want, got) = (&q["face"], face.as_ref().unwrap());
        diff.outlines(&format!("{at} face"), &outlines_of(&want["outlines"]), &got.outlines);
        let edges = want["edges"].as_array().unwrap();
        if diff.exact(&format!("{at} edges"), edges.len(), got.edges.len()) {
            for (i, (w, g)) in edges.iter().zip(&got.edges).enumerate() {
                let e = format!("{at} edge {i}");
                diff.exact(
                    &e,
                    (w["kind"].as_str().unwrap(), f(&w["depth"])),
                    (g.kind.name(), g.depth),
                );
                diff.point(&format!("{e} a"), point(&w["a"]), g.a);
                diff.point(&format!("{e} b"), point(&w["b"]), g.b);
                diff.point(&format!("{e} normal"), point(&w["normal"]), g.normal);
            }
        }
        let index = nearest_loop(&got.outlines, root);
        if diff.answered(&format!("{at} stone"), &q["stone"], &stone_at(spec, root, z)) {
            let want_index = usize::try_from(q["stone"]["index"].as_u64().unwrap()).unwrap();
            diff.exact(&format!("{at} stone's loop"), Some(want_index), index);
        }
    }
    for (name, got) in [
        ("stone", stone_at(spec, root, z)),
        ("edge_stone", edge_stone_at(spec, root, z)),
    ] {
        if diff.answered(&format!("{at} {name}"), &q[name], &got) {
            diff.outline(&format!("{at} {name}"), &outline(&q[name]["outline"]), &got.unwrap());
        }
    }
    let fins = KitFins::new(spec);
    let want = &q["fins"];
    let places = fins.places(z);
    if diff.answered(&format!("{at} fins"), want, &places) {
        let ids = |v: &Value| -> Vec<usize> {
            v.as_array()
                .unwrap()
                .iter()
                .map(|i| usize::try_from(i.as_u64().unwrap()).unwrap())
                .collect()
        };
        diff.exact(&format!("{at} places"), ids(&want["places"]), places.unwrap());
        diff.outlines(
            &format!("{at} fin stone"),
            &outlines_of(&want["stone"]),
            &fins.stone(z).unwrap(),
        );
        let feet = fins.footprints(z).unwrap();
        diff.outlines(&format!("{at} footprints"), &outlines_of(&want["footprints"]), &feet);
        let exposed: Vec<Vec<usize>> = want["exposed"].as_array().unwrap().iter().map(ids).collect();
        diff.exact(&format!("{at} exposed"), exposed, fins.exposed(z).unwrap());
        let faces = fins.faces(z).unwrap();
        for (i, (w, g)) in want["faces"].as_array().unwrap().iter().zip(&faces).enumerate() {
            let w: Vec<Vec2> = w
                .as_array()
                .unwrap()
                .iter()
                .flat_map(|ab| [point(&ab[0]), point(&ab[1])])
                .collect();
            let g: Vec<Vec2> = g.iter().flat_map(|(a, b)| [*a, *b]).collect();
            diff.outline(&format!("{at} fin {i} faces"), &w, &g);
        }
        for (place, foot) in fins.places(z).unwrap().into_iter().zip(&feet) {
            diff.exact(
                &format!("{at} footprint {place}"),
                Some(foot.clone()),
                fins.footprint(place, z).unwrap(),
            );
        }
    }
}

#[test]
fn the_crate_matches_the_python_face_query() {
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    if !oracle::fresh(NAME, Path::new(FIXTURE), &repo, &INPUTS).unwrap() {
        return;
    }
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let fk = face_kit(&Kit::load(&repo).unwrap()).unwrap();
    let mut diff = Diff::default();
    kit_matches(&dump, &fk, &mut diff);
    let root = point(&dump["root"]);
    let mut heights = 0;
    for t in dump["towers"].as_array().unwrap() {
        let spec = spec_of(t, fk);
        for (i, p) in t["proud"].as_array().unwrap().iter().enumerate() {
            for s in p["samples"].as_array().unwrap() {
                let z = f(&s["z"]);
                let got = outlines(&spec.proud[i], z).unwrap();
                diff.outlines(
                    &format!("{} proud {i} z {z:?}", spec.key.key()),
                    &outlines_of(&s["outlines"]),
                    &got,
                );
            }
        }
        for q in t["queries"].as_array().unwrap() {
            query(&spec, root, q, &mut diff);
            heights += 1;
        }
        let sh = &t["shadows"];
        let zs: Vec<f64> = sh["heights"].as_array().unwrap().iter().map(f).collect();
        let got = KitFins::new(&spec).shadows(&zs);
        if diff.answered(&format!("{} shadows", spec.key.key()), &sh["hulls"], &got) {
            diff.outlines(
                &format!("{} shadows", spec.key.key()),
                &outlines_of(&sh["hulls"]),
                &got.unwrap(),
            );
        }
    }
    assert!(heights > 0, "the dump holds no heights");
    let shown: Vec<&String> = diff.0.iter().take(SHOWN).collect();
    assert!(
        diff.0.is_empty(),
        "{} mismatches over {heights} heights; the first:\n{shown:#?}",
        diff.0.len()
    );
}
