//! The Shell against the Python's (roof-interfaces spec section 3e): builds `ShellData` from the seats the dump holds
//! (`oracle/dump_shell.py`, the file named by `SEOUL_ORACLE_SHELL`) and compares the sorted order, the cut edges, the
//! return, eases, bridges, r_in, the K table, the sectors, R and Z at 720 bearings, S on each lobe's grid, the spines,
//! mouths, spine feet, outline and mouth springs. Then prints the crease lines near the named SKY GATE case.
//! It reads the committed subset ([`FIXTURE`]), or a full dump:
//! SEOUL_ORACLE_SHELL=<dump.json> cargo test -p seoul-roofshell --test oracle -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::{Vec2, Vec3};
use seoul_core::facts::shell::{BridgeKind, ChainSource, ChainVertex, CreaseKind, Seat, ShellData, ShellParams};
use seoul_core::facts::{MemberFace, MemberSection, Truss};
use seoul_core::oracle::{self, OracleInput};
use seoul_roofshell::consts::TANGENT_STEP;
use seoul_roofshell::surface::window_bridge;
use seoul_roofshell::{Sector, ShellEval, build_shell};
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_SHELL";
/// The committed subset of the dump: `oracle/sample_shell.py`'s, which keeps every `EVERY`-th point of each lobe's S
/// grid, counted from the first and always with the last, and everything else whole (the full dump is over 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/shell.json");
/// The fixture's name in a STALE line.
const NAME: &str = "shell";
/// The repo inputs the test reads: none (the seats and params are the dump's), so the sidecar
/// (`tests/fixtures/shell.inputs`) holds the fingerprint of no inputs and the fixture is never stale.
const INPUTS: [OracleInput; 0] = [];
/// The repo, which the empty [`INPUTS`] never read.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// Values (plan points, bearings, R, Z): the spec's 1e-9.
const VALUE_TOL: f64 = 1e-9;
/// Differences over TANGENT_STEP (eases, bridge slopes): a value's tolerance over the step it is divided by.
const DIFF_TOL: f64 = VALUE_TOL / TANGENT_STEP;
/// S and the K table: the spec's 1e-9 relative.
const REL_TOL: f64 = 1e-9;
/// The named case (design section 1): SKY GATE's seat-line corner and the course-85 joint.
const NAMED: [(&str, f64, f64); 2] = [
    ("SKY GATE crest", 1530.8, -410.0),
    ("course 85 joint", 1528.05, -418.09),
];
/// How many of the nearest creases the report prints per point.
const NEAREST: usize = 6;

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
fn opt(v: &Value) -> Option<f64> {
    v.as_f64()
}

/// The worst deviation per family, printed at the end.
#[derive(Default)]
struct Worst(Vec<(&'static str, f64)>);

impl Worst {
    fn abs(&mut self, what: &'static str, got: f64, want: f64, tol: f64) {
        let d = (got - want).abs();
        assert!(d <= tol, "{what}: {got} against the Python's {want} ({d} over {tol})");
        self.note(what, d);
    }
    fn rel(&mut self, what: &'static str, got: f64, want: f64) {
        let d = (got - want).abs() / want.abs().max(1.0);
        assert!(d <= REL_TOL, "{what}: {got} against the Python's {want} ({d} relative)");
        self.note(what, d);
    }
    fn pt(&mut self, what: &'static str, got: Vec2, want: Vec2) {
        self.abs(what, got.x, want.x, VALUE_TOL);
        self.abs(what, got.y, want.y, VALUE_TOL);
    }
    fn note(&mut self, what: &'static str, d: f64) {
        match self.0.iter_mut().find(|(w, _)| *w == what) {
            Some(e) => e.1 = e.1.max(d),
            None => self.0.push((what, d)),
        }
    }
}

fn params(v: &Value) -> ShellParams {
    ShellParams {
        centre_z: f(&v["centre_z"]),
        mouth_crown_z: f(&v["mouth_crown_z"]),
        mouth_r: f(&v["mouth_r"]),
        crown_power: f(&v["crown_power"]),
        arch_power: f(&v["arch_power"]),
        arch_ease: f(&v["arch_ease"]),
        smooth_max: f(&v["smooth_max"]),
        smooth_grid: v["smooth_grid"].as_u64().expect("smooth_grid") as usize,
        normal_step: f(&v["normal_step"]),
        focus_back: f(&v["focus_back"]),
        rib_pitch: f(&v["rib_pitch"]),
        fan_ref: f(&v["fan_ref"]),
        fan_max: v["fan_max"].as_u64().expect("fan_max") as usize,
        outline_band: f(&v["outline_band"]),
        outline_slope: f(&v["outline_slope"]),
        arrival_axis: opt(&v["arrival_axis"]),
        landing_gap: opt(&v["landing_gap"]),
        landing_depth: opt(&v["landing_depth"]),
        landing_width: opt(&v["landing_width"]),
        landing_margin: opt(&v["landing_margin"]),
    }
}

/// A dumped seat. The Python's chains carry no tags (the Shell reads none), so every vertex is tagged `Bridge`; the
/// members carry no envelope id.
fn seat(v: &Value) -> Seat {
    let t = &v["truss"];
    let truss = Truss {
        angle: f(&t["angle"]),
        z: f(&t["z"]),
        w: f(&t["w"]),
        h: f(&t["h"]),
    };
    assert_eq!(
        truss.angle,
        f(&v["spine_angle"]),
        "the spine bearing is the truss's angle"
    );
    assert!(v["spine_start"].is_null(), "no seat carries a spine_start");
    let members = arr(&v["members"])
        .iter()
        .map(|m| MemberFace {
            a: p2(&m["a"]),
            b: p2(&m["b"]),
            out: p2(&m["out"]),
            z0: f(&m["z0"]),
            z1: f(&m["z1"]),
            id: String::new(),
        })
        .collect();
    Seat {
        key: serde_json::from_value(v["key"].clone()).expect("a tower key"),
        truss,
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
        members,
    }
}

fn sector_kind(s: Sector) -> (&'static str, usize, f64) {
    match s {
        Sector::Tower { tower } => ("tower", tower, 0.0),
        Sector::Mouth { mouth, share } => ("mouth", mouth, share),
        Sector::Return { mouth, share } => ("return", mouth, share),
    }
}

fn compare_build(d: &Value, s: &ShellData, w: &mut Worst) {
    let order: Vec<Value> = s.seats.iter().map(|q| serde_json::to_value(q.key).unwrap()).collect();
    assert_eq!(&order, arr(&d["order"]), "the seats' order");
    for (e, want) in s.edges.iter().zip(arr(&d["edges"])) {
        assert_eq!(
            e.chain.len(),
            arr(&want["chain"]).len(),
            "an edge's chain length after the cut"
        );
        for (p, q) in e.chain.iter().zip(arr(&want["chain"])) {
            w.pt("edge chains", *p, p2(q));
        }
        w.abs("edge a0, span", e.a0, f(&want["a0"]), VALUE_TOL);
        w.abs("edge a0, span", e.span, f(&want["span"]), VALUE_TOL);
    }
    assert_eq!(s.returns.len(), arr(&d["returns"]).len(), "the returns");
    for (r, want) in s.returns.iter().zip(arr(&d["returns"])) {
        assert_eq!(r.mouth as u64, want["mouth"].as_u64().unwrap(), "the arrival mouth");
        w.pt("return E, J", r.e, p2(&want["e"]));
        w.pt("return E, J", r.j, p2(&want["j"]));
        w.abs("return ray, width", r.ray, f(&want["ray"]), VALUE_TOL);
        w.abs("return ray, width", r.width, f(&want["width"]), VALUE_TOL);
        assert_eq!(r.face.is_some(), !want["face"].is_null());
        if let Some(face) = r.face {
            w.pt("return face", face.corner, p2(&want["face"][0]));
            w.pt("return face", face.normal, p2(&want["face"][1]));
        }
        let (j, inner) = s.return_cut(r.mouth, f(&d["edge_w"])).unwrap();
        w.pt("return cut", j, p2(&want["cut"][0]));
        w.pt("return cut", inner, p2(&want["cut"][1]));
    }
    for (e, want) in s.eases.iter().zip(arr(&d["eases"])) {
        assert_eq!(e.mouth as u64, want[0].as_u64().unwrap());
        w.abs("eases", e.jump, f(&want[1]), DIFF_TOL);
    }
    assert_eq!(s.bridges.len(), arr(&d["bridges"]).len(), "the bridges");
    for (b, want) in s.bridges.iter().zip(arr(&d["bridges"])) {
        for (got, key) in [(b.start, "start"), (b.width, "width"), (b.r0, "r0"), (b.r1, "r1")] {
            w.abs("bridge ends", got, f(&want[key]), VALUE_TOL);
        }
        w.abs("bridge slopes", b.d0, f(&want["d0"]), DIFF_TOL);
        w.abs("bridge slopes", b.d1, f(&want["d1"]), DIFF_TOL);
    }
    w.abs("r_in", s.r_in, f(&d["r_in"]), VALUE_TOL);
    let tab = &d["table"];
    w.abs("K table step", s.table.step, f(&tab["step"]), 0.0);
    for (got, want) in [(&s.table.cum, &tab["cum"]), (&s.table.cum2, &tab["cum2"])] {
        assert_eq!(got.len(), arr(want).len());
        for (g, q) in got.iter().zip(arr(want)) {
            w.rel("K table", *g, f(q));
        }
    }
}

fn compare_queries(d: &Value, s: &ShellData, w: &mut Worst) {
    for b in arr(&d["bearings"]) {
        let t = f(&b["t"]);
        let (kind, index, share) = sector_kind(s.sector(t).unwrap());
        assert_eq!(
            (kind, index as u64),
            (b["kind"].as_str().unwrap(), b["index"].as_u64().unwrap()),
            "sector at {t}"
        );
        w.abs("sector shares", share, f(&b["share"]), VALUE_TOL);
        w.abs("edge_radius", s.edge_radius(t).unwrap(), f(&b["r"]), VALUE_TOL);
        w.abs("edge_height", s.edge_height(t).unwrap(), f(&b["z"]), VALUE_TOL);
    }
    for lobe in arr(&d["lobes"]) {
        for q in arr(lobe) {
            w.rel(
                "height on the lobe grids",
                s.height(Vec2::new(f(&q[0]), f(&q[1]))).unwrap(),
                f(&q[2]),
            );
        }
    }
    let n = s.seats.len();
    for i in 0..n {
        for (g, q) in s.spine(i, 32).unwrap().iter().zip(arr(&d["spines"][i])) {
            let want = p3(q);
            w.pt("spines (plan)", g.plan(), want.plan());
            w.rel("spines (S)", g.z, want.z);
        }
        w.pt("spine feet", s.spine_foot(i).unwrap(), p2(&d["spine_feet"][i]));
        for (g, q) in s.mouth(i, 48).unwrap().iter().zip(arr(&d["mouths"][i])) {
            let want = p3(q);
            w.pt("mouths", g.plan(), want.plan());
            w.abs("mouths", g.z, want.z, VALUE_TOL);
        }
    }
    let outline = s.outline(d["edge_samples"].as_u64().unwrap() as usize).unwrap();
    assert_eq!(outline.len(), arr(&d["outline"]).len(), "the outline's length");
    for (g, q) in outline.iter().zip(arr(&d["outline"])) {
        w.pt("outline", *g, p2(q));
    }
    for (g, q) in s.mouth_springs().unwrap().iter().zip(arr(&d["mouth_springs"])) {
        w.pt("mouth springs", *g, p2(q));
    }
}

fn crease_report(s: &ShellData) {
    for (name, x, y) in NAMED {
        let p = Vec2::new(x, y);
        let sector = s.sector(s.bearing(p)).unwrap();
        println!(
            "{name} ({x}, {y}): bearing {:.6}, {sector:?}, S {:.3}",
            s.bearing(p),
            s.height(p).unwrap()
        );
        if let Some(b) = window_bridge(s, s.bearing(p)).and_then(|b| s.bridges.get(b)) {
            println!(
                "  under the window bridge {:?} (bearing {:.6} to {:.6})",
                b.kind,
                b.start,
                b.start + b.width
            );
            if let BridgeKind::Beak { tower, vertex } = b.kind
                && let Some(c) = s
                    .creases
                    .iter()
                    .find(|c| c.kind == CreaseKind::ChainVertex { tower, vertex })
            {
                println!(
                    "  its beak's crease: bearing {:.6} polyline {:?} bend {:?}",
                    c.bearing, c.polyline, c.bend
                );
            }
        }
        for near in s.creases_near(p).iter().take(NEAREST) {
            let c = &s.creases[near.index];
            println!(
                "  {:.3} studs: {:?} lobe {} bearing {:.6} polyline {:?} bend {:?}",
                near.distance, c.kind, c.lobe, c.bearing, c.polyline, c.bend
            );
        }
    }
}

#[test]
fn shell_matches_the_python() {
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), Path::new(REPO), &INPUTS).unwrap() {
        return;
    }
    let d: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let seats = arr(&d["seats"]).iter().map(seat).collect();
    let s = build_shell(p2(&d["root"]), seats, params(&d["params"])).unwrap();
    let mut w = Worst::default();
    compare_build(&d, &s, &mut w);
    compare_queries(&d, &s, &mut w);
    for (what, d) in &w.0 {
        println!("{what}: worst {d:e}");
    }
    crease_report(&s);
}
