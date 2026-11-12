//! The spines oracle's reader (tests only): the dump `oracle/dump_spines.py` writes, its Shell built from the dumped
//! seats, the spine rules from Kit, the Python's curves and the `fixture` keep-outs the Python's member rule stands
//! for.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::solid::prism::Prism;
use geom::{Solid, Vec2, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::facts::shell::{ChainSource, ChainVertex, Seat, ShellData, ShellParams};
use seoul_core::facts::{MemberFace, MemberSection, SpineCurve, Truss};
use seoul_core::oracle::{self, OracleInput};
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::names::keepout::{FIXTURE as FIXTURE_CLASS, class};
use seoul_roof::spines::consts::SpineRules;
use seoul_roofshell::build_shell;
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ORACLE: &str = "SEOUL_ORACLE_SPINES";
/// The committed dump (whole: under 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/spines.json");
/// The fixture's name in a STALE line.
const NAME: &str = "spines";
/// The repo inputs the test reads (the spine rules' Kit values; the Shell and curves are the dump's).
const INPUTS: [OracleInput; 3] = [
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
];
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The dump, or `None` when the fixture's inputs moved (a STALE line is printed).
pub fn dump() -> Option<Value> {
    let path = std::env::var(ORACLE).map_or_else(|_| PathBuf::from(FIXTURE), PathBuf::from);
    if std::env::var_os(ORACLE).is_none() && !oracle::fresh(NAME, Path::new(FIXTURE), &repo(), &INPUTS).unwrap() {
        return None;
    }
    Some(serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap())
}

/// The design's parity tolerance (`docs/detail-notes/62/rust-roof.md` section 9).
pub const PARITY: f64 = 1e-9;

pub fn f(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
pub fn p2(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}
pub fn p3(v: &Value) -> Vec3 {
    Vec3::new(f(&v[0]), f(&v[1]), f(&v[2]))
}
pub fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
pub fn pts(v: &Value) -> Vec<Vec3> {
    arr(v).iter().map(p3).collect()
}

fn usize_of(v: &Value) -> usize {
    usize::try_from(v.as_u64().expect("a count")).unwrap()
}

/// The dump's Shell parameters.
pub fn params(v: &Value) -> ShellParams {
    ShellParams {
        centre_z: f(&v["centre_z"]),
        mouth_crown_z: f(&v["mouth_crown_z"]),
        mouth_r: f(&v["mouth_r"]),
        crown_power: f(&v["crown_power"]),
        arch_power: f(&v["arch_power"]),
        arch_ease: f(&v["arch_ease"]),
        smooth_max: f(&v["smooth_max"]),
        smooth_grid: usize_of(&v["smooth_grid"]),
        normal_step: f(&v["normal_step"]),
        focus_back: f(&v["focus_back"]),
        rib_pitch: f(&v["rib_pitch"]),
        fan_ref: f(&v["fan_ref"]),
        fan_max: usize_of(&v["fan_max"]),
        outline_band: f(&v["outline_band"]),
        outline_slope: f(&v["outline_slope"]),
        arrival_axis: v["arrival_axis"].as_f64(),
        landing_gap: v["landing_gap"].as_f64(),
        landing_depth: v["landing_depth"].as_f64(),
        landing_width: v["landing_width"].as_f64(),
        landing_margin: v["landing_margin"].as_f64(),
    }
}

/// A dumped member face (no envelope id: the Python's members carry none).
pub fn member(m: &Value) -> MemberFace {
    MemberFace {
        id: String::new(),
        a: p2(&m["a"]),
        b: p2(&m["b"]),
        out: p2(&m["out"]),
        z0: f(&m["z0"]),
        z1: f(&m["z1"]),
    }
}

/// A dumped seat; its chains untagged (the Shell reads no tag).
pub fn seat(v: &Value) -> Seat {
    let t = &v["truss"];
    Seat {
        key: serde_json::from_value(v["key"].clone()).expect("a tower key"),
        truss: Truss {
            angle: f(&t["angle"]),
            z: f(&t["z"]),
            w: f(&t["w"]),
            h: f(&t["h"]),
        },
        spine_section: MemberSection {
            w: f(&v["spine_section"][0]),
            h: f(&v["spine_section"][1]),
        },
        spring: p2(&v["spring"]),
        spring_z: f(&v["spring_z"]),
        deck_z: f(&v["deck_z"]),
        face: arr(&v["face"]).iter().map(p2).collect(),
        edge: arr(&v["edge"])
            .iter()
            .map(|p| ChainVertex {
                p: p2(p),
                source: ChainSource::Bridge,
            })
            .collect(),
        members: arr(&v["members"]).iter().map(member).collect(),
    }
}

/// The Shell from the dump's seats.
pub fn shell(d: &Value) -> ShellData {
    let seats = arr(&d["seats"]).iter().map(seat).collect();
    build_shell(p2(&d["root"]), seats, params(&d["params"])).unwrap()
}

/// The spine rules from the live Kit.
pub fn rules(repo: &Path) -> SpineRules {
    let kit = Kit::load(repo).unwrap();
    SpineRules {
        joint_tol: kit.number(&JOINT_TOL_PATH).unwrap(),
        coplanar_tol: kit.number(&COPLANAR_TOL_PATH).unwrap(),
        coplanar_set: kit.number(&COPLANAR_SET_PATH).unwrap(),
    }
}

/// A dumped curve record as the Rust fact.
pub fn curve(c: &Value) -> SpineCurve {
    SpineCurve {
        tower: serde_json::from_value(c["tower"].clone()).expect("a tower key"),
        spring: p3(&c["spring"]),
        points: pts(&c["points"]),
        section: MemberSection {
            w: f(&c["section"][0]),
            h: f(&c["section"][1]),
        },
    }
}

/// The Python's member rule as `fixture` keep-outs: each member face grown by `FIXTURE_CLEAR` across, along and
/// plumb (a box; the Python's rule rounds the ends, so the two agree wherever the nearest point of the face is inside
/// it, as at SKY GATE's beam 002).
pub fn fixture_keep_outs(owner: &NodeId, members: &[MemberFace]) -> Vec<KeepOut> {
    let c = RoofDims::FIXTURE_CLEAR;
    members
        .iter()
        .map(|m| {
            let e = (m.b - m.a) * (1.0 / (m.b - m.a).length());
            let n = m.out;
            let mut poly = vec![
                m.a - e * c - n * c,
                m.b + e * c - n * c,
                m.b + e * c + n * c,
                m.a - e * c + n * c,
            ];
            let area: f64 = (0..4).map(|i| poly[i].cross(poly[(i + 1) % 4])).sum();
            if area < 0.0 {
                poly.reverse();
            }
            let raw = Solid::Prism(Prism::new(&poly, m.z0 - c, m.z1 + c).unwrap());
            KeepOut::inflated(
                owner.clone(),
                class(FIXTURE_CLASS).unwrap(),
                &raw,
                Clearance::new("FIXTURE_CLEAR", 0.0).unwrap(),
            )
            .unwrap()
        })
        .collect()
}
