//! The edges oracle's reader (tests only): the dump `oracle/dump_edges.py` writes, its inputs read back as the Rust
//! edges take them (the Shell built from the dumped seats, the spine curves, the wall's shoes) and a comparer within the
//! design's parity tolerance that keeps what differs.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

pub mod rows;

use geom::{Vec2, Vec3};
use serde_json::Value;

use seoul_core::facts::shell::{ChainSource, ChainVertex, Seat, ShellData, ShellParams};
use seoul_core::facts::{MemberFace, MemberSection, SpineCurve, Truss};
use seoul_roofshell::build_shell;
use seoul_roofshell::slides::Shoes;

/// The design's parity tolerance (`docs/detail-notes/62/rust-roof.md` section 9: values within 1e-9).
pub const PARITY: f64 = 1e-9;
/// How many mismatches to print.
pub const SHOWN: usize = 40;

/// A float written as its repr (or a plain JSON number).
pub fn num(v: &Value) -> f64 {
    match v {
        Value::String(s) => s.parse().expect("a float as its repr"),
        other => other.as_f64().expect("a number"),
    }
}

pub fn opt(v: &Value) -> Option<f64> {
    (!v.is_null()).then(|| num(v))
}

pub fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}

pub fn p2(v: &Value) -> Vec2 {
    Vec2::new(num(&v[0]), num(&v[1]))
}

pub fn p3(v: &Value) -> Vec3 {
    Vec3::new(num(&v[0]), num(&v[1]), num(&v[2]))
}

pub fn idx(v: &Value) -> usize {
    usize::try_from(v.as_u64().expect("an index")).unwrap()
}

fn params(v: &Value) -> ShellParams {
    ShellParams {
        centre_z: num(&v["centre_z"]),
        mouth_crown_z: num(&v["mouth_crown_z"]),
        mouth_r: num(&v["mouth_r"]),
        crown_power: num(&v["crown_power"]),
        arch_power: num(&v["arch_power"]),
        arch_ease: num(&v["arch_ease"]),
        smooth_max: num(&v["smooth_max"]),
        smooth_grid: idx(&v["smooth_grid"]),
        normal_step: num(&v["normal_step"]),
        focus_back: num(&v["focus_back"]),
        rib_pitch: num(&v["rib_pitch"]),
        fan_ref: num(&v["fan_ref"]),
        fan_max: idx(&v["fan_max"]),
        outline_band: num(&v["outline_band"]),
        outline_slope: num(&v["outline_slope"]),
        arrival_axis: opt(&v["arrival_axis"]),
        landing_gap: opt(&v["landing_gap"]),
        landing_depth: opt(&v["landing_depth"]),
        landing_width: opt(&v["landing_width"]),
        landing_margin: opt(&v["landing_margin"]),
    }
}

/// A dumped seat (as the Shell oracle reads one: no chain tags, no envelope ids).
fn seat(v: &Value) -> Seat {
    let t = &v["truss"];
    assert!(v["spine_start"].is_null(), "no seat carries a spine_start");
    Seat {
        key: serde_json::from_value(v["key"].clone()).expect("a tower key"),
        truss: Truss {
            angle: num(&t["angle"]),
            z: num(&t["z"]),
            w: num(&t["w"]),
            h: num(&t["h"]),
        },
        spine_section: MemberSection {
            w: num(&v["spine_section"][0]),
            h: num(&v["spine_section"][1]),
        },
        spring: p2(&v["spring"]),
        spring_z: num(&v["spring_z"]),
        deck_z: num(&v["deck_z"]),
        face: arr(&v["face"]).iter().map(p2).collect(),
        edge: arr(&v["edge"])
            .iter()
            .map(|p| ChainVertex {
                p: p2(p),
                source: ChainSource::Bridge,
            })
            .collect(),
        members: arr(&v["members"])
            .iter()
            .map(|m| MemberFace {
                a: p2(&m["a"]),
                b: p2(&m["b"]),
                out: p2(&m["out"]),
                z0: num(&m["z0"]),
                z1: num(&m["z1"]),
                id: String::new(),
            })
            .collect(),
    }
}

/// The Shell built from the dumped seats.
pub fn shell(d: &Value) -> ShellData {
    let seats = arr(&d["seats"]).iter().map(seat).collect();
    build_shell(p2(&d["root"]), seats, params(&d["params"])).unwrap()
}

/// The dumped spine curves, in the dump's (the shell's) order.
pub fn curves(d: &Value) -> Vec<SpineCurve> {
    arr(&d["curves"])
        .iter()
        .map(|c| {
            let points: Vec<Vec3> = arr(&c["points"]).iter().map(p3).collect();
            SpineCurve {
                tower: serde_json::from_value(c["tower"].clone()).expect("a tower key"),
                spring: points[0],
                points,
                section: MemberSection {
                    w: num(&c["section"][0]),
                    h: num(&c["section"][1]),
                },
            }
        })
        .collect()
}

/// The dumped wall shoes.
pub fn shoes(d: &Value) -> Shoes {
    let s = &d["shoes"];
    Shoes {
        angles: arr(&s["angles"]).iter().map(num).collect(),
        reach: num(&s["reach"]),
        end_reach: num(&s["end_reach"]),
    }
}

/// Mismatches, counted, the worst per family and the first few kept.
#[derive(Default)]
pub struct Check {
    pub compared: usize,
    pub failed: Vec<String>,
    pub worst: Vec<(String, f64)>,
}

impl Check {
    pub fn fail(&mut self, at: &str, why: String) {
        self.failed.push(format!("{at}: {why}"));
    }

    fn note(&mut self, family: &str, d: f64) {
        match self.worst.iter_mut().find(|(f, _)| f == family) {
            Some(e) => e.1 = e.1.max(d),
            None => self.worst.push((family.to_owned(), d)),
        }
    }

    /// A value within `tol`, its family the path's first segment.
    pub fn within(&mut self, at: &str, want: f64, got: f64, tol: f64) {
        self.compared += 1;
        let d = (want - got).abs();
        self.note(at.split(['.', '[']).next().unwrap_or(at), d);
        if d.is_nan() || d > tol {
            self.fail(at, format!("python {want:?}, rust {got:?} ({d:e} over {tol:e})"));
        }
    }

    pub fn num(&mut self, at: &str, want: &Value, got: f64) {
        self.within(at, num(want), got, PARITY);
    }

    pub fn v2(&mut self, at: &str, want: &Value, got: Vec2) {
        self.num(&format!("{at}[0]"), &want[0], got.x);
        self.num(&format!("{at}[1]"), &want[1], got.y);
    }

    pub fn v3(&mut self, at: &str, want: &Value, got: Vec3) {
        for (k, g) in got.to_array().into_iter().enumerate() {
            self.num(&format!("{at}[{k}]"), &want[k], g);
        }
    }

    pub fn pairs3(&mut self, at: &str, want: &Value, got: &[[Vec3; 2]]) {
        if self.count(at, want, got.len()) {
            for (k, ab) in got.iter().enumerate() {
                self.v3(&format!("{at}[{k}].a"), &want[k][0], ab[0]);
                self.v3(&format!("{at}[{k}].b"), &want[k][1], ab[1]);
            }
        }
    }

    pub fn poly(&mut self, at: &str, want: &Value, got: &[Vec2]) {
        if self.count(at, want, got.len()) {
            for (k, p) in got.iter().enumerate() {
                self.v2(&format!("{at}[{k}]"), &want[k], *p);
            }
        }
    }

    /// The same count, else a failure (and no comparison of the items).
    pub fn count(&mut self, at: &str, want: &Value, got: usize) -> bool {
        self.compared += 1;
        let w = arr(want).len();
        if w != got {
            self.fail(at, format!("python {w} items, rust {got}"));
        }
        w == got
    }

    pub fn same<T: std::fmt::Debug + PartialEq>(&mut self, at: &str, want: T, got: T) {
        self.compared += 1;
        if want != got {
            self.fail(at, format!("python {want:?}, rust {got:?}"));
        }
    }

    pub fn report(&self, name: &str) {
        println!(
            "{name} oracle: {} values compared, {} differ",
            self.compared,
            self.failed.len()
        );
        for (family, d) in &self.worst {
            println!("  worst {family}: {d:e}");
        }
        for f in self.failed.iter().take(SHOWN) {
            println!("  {f}");
        }
    }
}
