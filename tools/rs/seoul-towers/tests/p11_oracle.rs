//! Package P11's Towers tier against the Python (design section 9): `shoe_pairs` and `housed_ranges`, given the
//! Python's own inputs from P11's dump (`seoul-roof/oracle/dump_p11.py`; the committed copy is seoul-roof's
//! `tests/fixtures/p11.json`, which both crates' tests read, its sidecar holding the fingerprint of no repo input, so
//! it is never stale):
//!   SEOUL_ORACLE_P11=<out.json> cargo test -p seoul-roof -p seoul-towers --test p11_oracle -- --nocapture
//!
//! - Shoes: the Ids, the springs they seat and every box number within [`VALUE_TOL`], from the dumped springs, rig
//!   envelopes and `SHOE_DEPTH`; and every tower is a kit tower (the recess path this port leaves out never runs).
//! - Housed: each tower's ring 0 from its kit form ([`ring0`]) point for point, `tower_of` for every column, and the
//!   housed ranges in order.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::{Vec2, Vec3};
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{MemberSection, RoofSpring, SpringRole};
use seoul_core::oracle::{self, OracleInput};
use seoul_towers::housed::{housed, ring0, tower_of};
use seoul_towers::shoes::shoes;
use seoul_towers::towers::ALL;
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_P11";
/// The committed dump (seoul-roof's).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../seoul-roof/tests/fixtures/p11.json");
/// The fixture's name in a STALE line.
const NAME: &str = "p11";
/// The repo inputs the test reads: none (module doc).
const INPUTS: [OracleInput; 0] = [];
/// The repo, which the empty [`INPUTS`] never read.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// Values: the design's parity (section 9), 1e-9.
const VALUE_TOL: f64 = 1e-9;

fn f(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
fn p2(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}
fn p3(v: &Value) -> Vec3 {
    Vec3::new(f(&v[0]), f(&v[1]), f(&v[2]))
}
fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn key(v: &Value) -> TowerKey {
    serde_json::from_value(v.clone()).expect("a tower key")
}
fn close(got: f64, want: f64, what: &str) {
    assert!((got - want).abs() <= VALUE_TOL, "{what}: Rust {got:?}, Python {want:?}");
}

fn dump() -> Option<Value> {
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), Path::new(REPO), &INPUTS).unwrap() {
        return None;
    }
    Some(serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap())
}

fn role(name: &str) -> RigRole {
    [
        RigRole::Footing,
        RigRole::Column,
        RigRole::ColumnFoot,
        RigRole::CollectingBeam,
    ]
    .into_iter()
    .find(|r| r.name() == name)
    .unwrap_or_else(|| panic!("no rig role {name}"))
}

fn rig(d: &Value) -> Vec<RigEnvelope> {
    arr(&d["rig_envelopes"])
        .iter()
        .map(|e| RigEnvelope {
            id: e["Id"].as_str().unwrap().to_owned(),
            role: role(e["Role"].as_str().unwrap()),
            c: p3(&e["C"]),
            s: p3(&e["S"]),
            yaw: f(&e["Yaw"]),
            exposed: e.get("Exposed").map(key),
        })
        .collect()
}

fn spring(v: &Value) -> RoofSpring {
    RoofSpring {
        tower: key(&v["tower"]),
        role: match v["role"].as_str().unwrap() {
            "spine" => SpringRole::Spine,
            "edge_l" => SpringRole::EdgeL,
            "edge_r" => SpringRole::EdgeR,
            other => panic!("no spring role {other}"),
        },
        point: p3(&v["point"]),
        dir: p2(&v["dir"]),
        section: MemberSection {
            w: f(&v["section"][0]),
            h: f(&v["section"][1]),
        },
    }
}

#[test]
fn the_shoes_match_the_python() {
    let Some(d) = dump() else { return };
    for (k, v) in d["kit"].as_object().unwrap() {
        assert_eq!(v["is_kit"].as_bool(), Some(true), "{k} is a kit tower");
    }
    let springs: Vec<RoofSpring> = arr(&d["springs"]).iter().map(spring).collect();
    let got = shoes(&springs, &rig(&d), f(&d["shoe_depth"])).unwrap();
    let want = arr(&d["shoe_pairs"]);
    assert_eq!(got.len(), want.len(), "the shoes");
    for (g, w) in got.iter().zip(want) {
        let (e, box_) = (&g.envelope, &w["shoe"]);
        assert_eq!(e.id, box_["Id"].as_str().unwrap(), "the shoe's Id");
        assert_eq!(g.spring, spring(&w["spring"]), "{}'s spring", e.id);
        let (c, s) = (p3(&box_["C"]), p3(&box_["S"]));
        for (a, b) in [
            (e.c.x, c.x),
            (e.c.y, c.y),
            (e.c.z, c.z),
            (e.s.x, s.x),
            (e.s.y, s.y),
            (e.s.z, s.z),
        ] {
            close(a, b, &format!("{}'s box", e.id));
        }
        close(e.yaw, f(&box_["Yaw"]), &format!("{}'s yaw", e.id));
    }
    println!("p11 shoes: {} shoe(s) match the Python within {VALUE_TOL:e}", got.len());
}

fn shape(v: &Value) -> Shape {
    let points: Vec<Vec2> = arr(&v["points"]).iter().map(p2).collect();
    let kinds = vec![FaceKind::Main; points.len()];
    Shape { points, kinds }
}

fn form(v: &Value) -> PlacedForm {
    PlacedForm {
        centre: Vec2::ZERO,
        bearing_deg: 0.0,
        blocks: arr(&v["blocks"])
            .iter()
            .map(|b| Block {
                bottom: shape(&b["bottom"]),
                top: shape(&b["top"]),
                z0: f(&b["z0"]),
                z1: f(&b["z1"]),
            })
            .collect(),
        collar: (0.0, 0.0),
        collar_outline: Vec::new(),
    }
}

#[test]
fn the_housed_ranges_match_the_python() {
    let Some(d) = dump() else { return };
    let mut rings = Vec::new();
    for k in ALL {
        let kit = &d["kit"][k.key()];
        let got = ring0(&form(kit)).unwrap();
        let want: Vec<Vec2> = arr(&kit["ring0"]).iter().map(p2).collect();
        assert_eq!(got.len(), want.len(), "{k:?}'s ring 0");
        for (g, w) in got.iter().zip(&want) {
            close(g.x, w.x, "a ring 0 point");
            close(g.y, w.y, "a ring 0 point");
        }
        rings.push((k, got));
    }
    let envelopes = rig(&d);
    for e in envelopes.iter().filter(|e| e.role == RigRole::Column) {
        let want = key(&d["tower_of"][&e.id]);
        assert_eq!(
            tower_of(Vec2::new(e.c.x, e.c.y), &rings).unwrap(),
            want,
            "{}'s tower",
            e.id
        );
    }
    let got = housed(&envelopes, &rings).unwrap();
    let want = arr(&d["housed_ranges"]);
    assert_eq!(got.len(), want.len(), "the housed columns");
    for (g, w) in got.iter().zip(want) {
        assert_eq!(g.column, w["column"].as_str().unwrap(), "the columns' order");
        assert_eq!(g.ranges.len(), arr(&w["ranges"]).len(), "{}'s ranges", g.column);
        for (r, q) in g.ranges.iter().zip(arr(&w["ranges"])) {
            close(r.z0, f(&q[0]), &g.column);
            close(r.z1, f(&q[1]), &g.column);
        }
    }
    println!(
        "p11 housed: 3 ring 0s, every column's tower and {} housed column(s) match the Python",
        got.len()
    );
}
