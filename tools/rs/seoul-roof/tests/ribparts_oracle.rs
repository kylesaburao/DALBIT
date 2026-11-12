//! The rib parts, node groups and cross pieces against the Python's (package P14), from the dump
//! `oracle/dump_ribparts.py` writes (its header says how to run it; `oracle/sample_ribparts.py` how the committed
//! fixture is sampled: every 25th laid run and every 40th node, the members' rows, the cross pieces' tries and the
//! counts whole).
//!
//! - Parity given the Python's frames: each sampled run's parts (pieces, end fills, caps, mitres and pads) laid from
//!   the Python's frames, draw-backs and end stops, with no keep-out but the turn's own parts (as the Python's mitre
//!   tests its pads), against the parts the Python emitted; each sampled node from the frames its depth read.
//!   Deviations past a lattice step and differing counts are printed by component; the caps take
//!   [`seoul_roof::ribs::pieces::CAP_PASSES`] passes where the Python takes up to `CAP_ROUNDS`, and a pad's way is
//!   chosen by `PadClear` where the Python also tests coplanar faces.
//! - The whole lattice built in Rust (`tests/lattice`), with its invariants: no lattice part in a member's solid, the
//!   hub or a node, every node clear of the members and the hub, and every piece end off a station touching a member
//!   or another lattice part within `JOINT_TOL` (the hub's ends exempt). Its counts print beside the Python's after the
//!   resolve pass (the Python's after its fin holes as well; Rust has none, decision 1).
//! - Each node kind built through its graph inputs gives what the pure functions give.
//!
//! SEOUL_ORACLE_RIBPARTS=<dump.json> cargo test -p seoul-roof --test ribparts_oracle -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod lattice;
mod support;

use std::collections::BTreeMap;
use std::sync::Arc;

use geom::{Vec2, Vec3};
use graph::{BuildInputs, InputId, NodeId};
use keepout::{KeepOut, TileGrid, TileKeepOuts, TileKey, tile_node_id};
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::sources::kit_path;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::ElementOut;
use seoul_roof::joint::mitre::Shape;
use seoul_roof::joint::wedge::{Piece, RunFrame};
use seoul_roof::lattice::lines::lobe_lines;
use seoul_roof::lattice::lines_id;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{HUB, LATTICE, STRUCTURE, class};
use seoul_roof::names::kinds::Layer;
use seoul_roof::names::rows::component;
use seoul_roof::names::rows::family::FIRST;
use seoul_roof::primaries::shell_id;
use seoul_roof::ribs::RibKey;
use seoul_roof::ribs::face::Plane;
use seoul_roof::ribs::frames::{crossings_id, ribframes_id};
use seoul_roof::ribs::lay::EndStop;
use seoul_roof::ribs::nodes::{NodesSpec, build_nodes, node, node_group};
use seoul_roof::ribs::parts::{Landing, RibSpec, build_rib, classes, rib_id, rib_parts};
use seoul_roof::ribs::pieces::{PadRule, PartCtx, backed, lay_parts};
use seoul_roof::ribs::reads::registry_of;
use seoul_roof::ribs::reserve::Reserve;
use seoul_roof::ribs::stop::Stop;
use serde_json::Value;

/// A deviation the game could show: one step of the output lattice (`geom::lattice::MILLI`).
const SHOWN: f64 = 1.0 / geom::lattice::MILLI as f64;

fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn num(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
fn v3(v: &Value) -> Vec3 {
    let a = arr(v);
    Vec3::new(num(&a[0]), num(&a[1]), num(&a[2]))
}

fn frame(v: &Value) -> RunFrame {
    RunFrame {
        o: v3(&v["o"]),
        t: v3(&v["t"]),
        up: v3(&v["up"]),
        b: v3(&v["b"]),
        length: num(&v["length"]),
    }
}

fn pieces_of(v: &Value, frames: &[RunFrame]) -> Vec<Option<Piece>> {
    arr(v)
        .iter()
        .zip(frames)
        .map(|(p, f)| {
            p.as_array().map(|lh| Piece {
                f: *f,
                lo: num(&lh[0]),
                hi: num(&lh[1]),
            })
        })
        .collect()
}

fn python_shape(p: &Value) -> Shape {
    let s = arr(&p["size"]);
    Shape {
        c: v3(&p["c"]),
        ex: v3(&p["ex"]),
        ey: v3(&p["ey"]),
        size: [num(&s[0]), num(&s[1]), num(&s[2])],
    }
}

/// The worst deviations and the counts past a lattice step, by component.
#[derive(Default)]
struct Tally {
    worst: BTreeMap<String, f64>,
    shown: BTreeMap<String, usize>,
    compared: BTreeMap<String, usize>,
    counts: BTreeMap<String, (usize, usize)>,
}

impl Tally {
    fn shape(&mut self, what: &str, got: &Shape, want: &Shape) -> f64 {
        let mut d: f64 = 0.0;
        for (g, w) in [(got.c, want.c), (got.ex, want.ex), (got.ey, want.ey)] {
            d = d.max((g - w).length());
        }
        for (g, w) in got.size.iter().zip(want.size) {
            d = d.max((g - w).abs());
        }
        let e = self.worst.entry(what.to_owned()).or_insert(0.0);
        *e = e.max(d);
        *self.compared.entry(what.to_owned()).or_insert(0) += 1;
        if d > SHOWN {
            *self.shown.entry(what.to_owned()).or_insert(0) += 1;
        }
        d
    }
    fn count(&mut self, what: &str, got: usize, want: usize) {
        let e = self.counts.entry(what.to_owned()).or_insert((0, 0));
        e.0 += got;
        e.1 += want;
    }
    fn print(&self, title: &str) {
        println!("{title}");
        for (k, n) in &self.compared {
            println!(
                "  {k}: {n} compared, worst {:.3e}, {} past a lattice step",
                self.worst[k],
                self.shown.get(k).copied().unwrap_or(0)
            );
        }
        for (k, (g, w)) in &self.counts {
            println!("  {k}: Rust {g}, Python {w}");
        }
    }
}

/// The end stops the Python made, read from its `end_at` records: each end's piece, stop, draw-back and cut, and the
/// pieces after its ends were cut.
fn python_ends(run: &Value, frames: &[RunFrame], coplanar_set: f64) -> (Vec<Option<Piece>>, Vec<(EndStop, bool)>) {
    let backs: Vec<(f64, f64)> = arr(&run["emit"]["backs"])
        .iter()
        .map(|b| (num(&b[0]), num(&b[1])))
        .collect();
    let mut cur = backed(frames, &backs);
    let mut ends = Vec::new();
    for e in arr(&run["ends"]) {
        let after = pieces_of(&e["after"], frames);
        let high = e["high"].as_bool().unwrap();
        let k = (0..after.len()).find(|&k| after[k].is_some() && after[k] != cur[k]);
        let last = arr(&e["stops"]).last().filter(|s| !s["stop"].is_null());
        if let (Some(k), Some(s)) = (k, last) {
            let st = &s["stop"];
            let stop = Stop {
                s: num(&st["s"]),
                across: st["across"].as_bool().unwrap(),
                far: num(&st["far"]),
                fill: num(&st["fill"]),
                met: Plane {
                    q: v3(&st["met"]["q"]),
                    m: v3(&st["met"]["m"]),
                },
            };
            let back = if stop.fill > coplanar_set {
                arr(&e["fills"]).last().map_or(0.0, |f| num(&f["back"]))
            } else {
                0.0
            };
            let pc = after[k].unwrap();
            ends.push((
                EndStop {
                    piece: k,
                    stop,
                    landed: s["landed"].as_bool().unwrap(),
                    back,
                    cut: if high { pc.hi } else { pc.lo },
                },
                high,
            ));
        }
        cur = after;
    }
    (cur, ends)
}

/// Each part of one component in order, Rust's beside the Python's.
fn by_component<'a>(parts: impl Iterator<Item = (&'a str, Shape)>) -> BTreeMap<&'a str, Vec<Shape>> {
    let mut out: BTreeMap<&str, Vec<Shape>> = BTreeMap::new();
    for (c, s) in parts {
        out.entry(c).or_default().push(s);
    }
    out
}

#[test]
fn run_parts_match_the_python_given_its_frames() {
    let Some(d) = lattice::dump(true) else { return };
    let i = lattice::inputs(&d, &support::repo());
    let pc = PartCtx {
        sh: &i.shell,
        rules: &i.rules,
        joint: &i.joint,
    };
    let empty: Vec<KeepOut> = Vec::new();
    let lattice_class = [class(LATTICE).unwrap()];
    let owner = ids::roof("rib", "oracle").unwrap();
    let pads = PadRule {
        source: empty.as_slice(),
        classes: &lattice_class,
        owner: &owner,
        own: &lattice_class[0],
    };
    let mut t = Tally::default();
    for run in arr(&d["runs"]) {
        let frames: Vec<RunFrame> = arr(&run["frames"]).iter().map(frame).collect();
        let (full, ends) = python_ends(run, &frames, i.rules.coplanar_set);
        if !run["full"].is_null() {
            assert_eq!(full, pieces_of(&run["full"], &frames), "the pieces after the ends");
        }
        let got = lay_parts(&pc, &frames, &full, &ends, &pads).unwrap();
        let rust = by_component(got.parts.iter().map(|p| (p.kind.component(), p.shape)));
        let python = by_component(
            arr(&run["emit"]["parts"])
                .iter()
                .map(|p| (p["component"].as_str().unwrap(), python_shape(p))),
        );
        for c in [component::RIB, component::RIB_FILL, component::RIB_CAP] {
            let (g, w) = (
                rust.get(c).map_or(&[][..], Vec::as_slice),
                python.get(c).map_or(&[][..], Vec::as_slice),
            );
            t.count(c, g.len(), w.len());
            if g.len() == w.len() {
                for (n, (a, b)) in g.iter().zip(w).enumerate() {
                    if t.shape(c, a, b) > SHOWN {
                        println!(
                            "  lobe {} family {} rib {}: {c} {n} at {:?} sized {:?}, the Python's at {:?} sized {:?}",
                            run["lobe"], run["family"], run["index"], a.c, a.size, b.c, b.size
                        );
                    }
                }
            }
        }
    }
    t.print("run parts given the Python's frames and stops:");
    assert!(t.compared.get(component::RIB).copied().unwrap_or(0) > 0);
    assert_eq!(t.shown.get(component::RIB), None, "every piece within a lattice step");
}

#[test]
fn nodes_match_the_python_given_their_frames() {
    let Some(d) = lattice::dump(true) else { return };
    let i = lattice::inputs(&d, &support::repo());
    let mut t = Tally::default();
    let mut lines = BTreeMap::new();
    let mut left = 0;
    for n in arr(&d["nodes"]) {
        let parts = arr(&n["parts"]);
        if parts.is_empty() {
            left += 1;
            continue;
        }
        let k = usize::try_from(n["lobe"].as_u64().unwrap()).unwrap();
        let ll = lines.entry(k).or_insert_with(|| lobe_lines(&i.shell, k).unwrap());
        let find = |fam: usize, idx: u64| *ll.families[fam].iter().find(|l| l.index as u64 == idx).unwrap();
        let first = find(0, n["first"].as_u64().unwrap());
        let second = find(1, n["second"].as_u64().unwrap());
        let frames: Vec<RunFrame> = arr(&n["frames"]).iter().map(frame).collect();
        let xy = Vec2::new(num(&n["xy"][0]), num(&n["xy"][1]));
        let number = usize::try_from(n["number"].as_u64().unwrap()).unwrap();
        let got = node(&i.shell, &i.rules, number, (&first, &second), xy, &frames).unwrap();
        let mut d_top = (got.top - num(&n["top"])).abs();
        d_top = d_top.max(0.0);
        assert!(
            d_top <= SHOWN,
            "node {number}: top {} against {}",
            got.top,
            num(&n["top"])
        );
        let rust = std::iter::once(got.plate).chain(got.bolts).chain(got.tenons);
        for (g, w) in rust.zip(parts) {
            let _ = t.shape(w["component"].as_str().unwrap(), &g, &python_shape(w));
        }
    }
    t.print("nodes given the Python's frames:");
    println!("  nodes the Python left out (a member stand-in's footprint): {left} sampled");
    assert!(t.shown.is_empty(), "every node part within a lattice step");
}

/// An element with no rows holding `facts`.
fn wrap<T>(id: &NodeId, facts: T) -> ElementOut<T> {
    ElementOut {
        rows: seoul_core::ElementRows::new(seoul_core::ElementId::new(id.as_str()).unwrap()),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    }
}

fn encoded<T: serde::Serialize>(out: &ElementOut<T>) -> Arc<[u8]> {
    graph::encode(out).unwrap().into_bytes().into()
}

/// The node kinds built through their graph inputs give what the pure functions give (lobe 0's first node group and
/// first rib), their tiles one tile holding the members' keep-outs (a tile node's output is its `TileKeepOuts`).
#[test]
fn the_nodes_build_through_their_inputs() {
    let Some(d) = lattice::dump(false) else { return };
    let i = lattice::inputs(&d, &support::repo());
    let (lines, frames, kept) = lattice::frames_of(&i, 0);
    let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
    let put = |values: &mut BTreeMap<InputId, Arc<[u8]>>, id: &NodeId, bytes: Arc<[u8]>| {
        values.insert(ids::link(Layer::Fill, id).unwrap(), bytes);
    };
    put(
        &mut values,
        &shell_id().unwrap(),
        encoded(&wrap(&shell_id().unwrap(), i.shell.clone())),
    );
    put(
        &mut values,
        &lines_id(0).unwrap(),
        encoded(&wrap(&lines_id(0).unwrap(), lines.clone())),
    );
    put(
        &mut values,
        &crossings_id(0).unwrap(),
        encoded(&wrap(&crossings_id(0).unwrap(), kept.clone())),
    );
    for f in frames.iter().flatten() {
        let id = ribframes_id(f.rib).unwrap();
        put(&mut values, &id, encoded(&wrap(&id, f.clone())));
    }
    for (path, v) in [
        (&JOINT_TOL_PATH[..], i.joint.tol),
        (&COPLANAR_SET_PATH[..], i.rules.coplanar_set),
        (&COPLANAR_TOL_PATH[..], i.coplanar_tol),
        (&JOINT_SECTION_PATH[..], i.joint.section),
        (&JOINT_ASPECT_PATH[..], i.joint.joint_aspect),
    ] {
        values.insert(
            InputId::Source(kit_path(path).unwrap()),
            graph::encode(&v).unwrap().into_bytes().into(),
        );
    }
    let lists: Vec<&[KeepOut]> = i.reserved.iter().map(Vec::as_slice).collect();
    let all: Vec<KeepOut> = i.reserved.iter().flatten().cloned().collect();
    let bounds = keepout::bounds_of(&all).unwrap().unwrap();
    let size = (bounds.max() - bounds.min()).length();
    let grid = TileGrid::new(bounds.min(), size).unwrap();
    let key = TileKey { i: 0, j: 0, k: 0 };
    let tile = TileKeepOuts::build(&grid, key, &lists).unwrap();
    assert_eq!(
        tile.entries.len(),
        all.len(),
        "the one tile holds every member keep-out"
    );
    let tile_id = tile_node_id(seoul_core::element::TOOL, ids::SECTION, key).unwrap();
    values.insert(
        ids::link(Layer::Fill, &tile_id).unwrap(),
        graph::encode(&tile).unwrap().into_bytes().into(),
    );
    let source = registry_of(std::slice::from_ref(&tile), &[]).unwrap();
    let inputs = BuildInputs::new(values);
    let first = &frames[0][0];
    let seconds: Vec<u32> = frames[1].iter().map(|f| f.rib.index).collect();
    let spec = NodesSpec {
        lobe: 0,
        first: first.rib.index,
        second: seconds,
        tiles: vec![tile_id.clone()],
    };
    let built = build_nodes(&inputs, &spec).unwrap();
    let classes2 = [class(STRUCTURE).unwrap(), class(HUB).unwrap()];
    let want = node_group(
        &i.shell,
        &i.rules,
        (&lines, &kept),
        (first, &frames[1]),
        (&source, &classes2),
    )
    .unwrap();
    assert_eq!(built.facts, want);
    assert_eq!(built.keep_outs.len(), built.rows.parts.len());
    let rib = RibKey {
        lobe: 0,
        family: FIRST,
        index: first.rib.index,
    };
    let built = build_rib(
        &inputs,
        &RibSpec {
            rib,
            tiles: vec![tile_id],
            touching: Vec::new(),
            landed: Vec::new(),
        },
    )
    .unwrap();
    let [clear, pad, land] = classes().unwrap();
    let id = rib_id(rib).unwrap();
    let own = class(LATTICE).unwrap();
    let pc = PartCtx {
        sh: &i.shell,
        rules: &i.rules,
        joint: &i.joint,
    };
    let want = rib_parts(
        &pc,
        first,
        &Landing {
            source: &source,
            classes: &land,
            landed: &[],
        },
        &PadRule {
            source: &source,
            classes: &pad,
            owner: &id,
            own: &own,
        },
        &Reserve {
            source: &source,
            classes: &clear,
            least: i.rules.coplanar_set,
            tol: i.joint.tol,
        },
    )
    .unwrap();
    assert_eq!(built.facts, want);
    assert_eq!(built.rows.id.as_str(), id.as_str());
    assert_eq!(built.rows.parts.len(), want.parts.len());
}
