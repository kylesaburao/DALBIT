//! The whole lattice built in Rust (package P14; `tests/lattice` builds it from the rib parts oracle's inputs, the
//! committed fixture `tests/fixtures/ribparts.json` unless SEOUL_ORACLE_RIBPARTS names a sample of another dump) and
//! its invariants (decisions 7 and 8):
//!
//! - no lattice part (rib or cross piece) meets a member's solid, the hub or a node past `JOINT_TOL`, and no node part
//!   meets a member or the hub;
//! - every piece end off a station touching a member or another lattice part within `JOINT_TOL` (`rib-end-touch`; the
//!   hub's ends exempt), but for the inner ends [`LOOSE_AT_TURNS`] pins by identity: the ends that touch nothing are
//!   asserted to be exactly those of the lobes built, and printed by their face's kind.
//!
//! The laid parts are checked as laid; their rows on the output lattice are counted apart (a pad at contact can pass
//! `JOINT_TOL` by the lattice's rounding, `geom::cut`'s note).
//!
//! Its figures print beside the Python's (`after` its resolve pass, the Rust's comparable figure, and `holed`, after
//! its fin holes, which Rust doesn't make, decision 1): parts by component, station joints, nodes, cross pieces and
//! their tries (the first try per lobe that differs), the sampled nodes' depths, and what placing the parts did.
//! One lobe by default; the whole lattice:
//! cargo test --release -p seoul-roof --test ribparts_lattice -- --ignored --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod lattice;
mod support;

use std::collections::BTreeMap;

use geom::Vec3;
use geom::gjk::{Proximity, proximity};
use keepout::{KeepOut, KeepOutSource, Registry, violations};
use seoul_core::consts::RoofDims;
use seoul_roof::joint::mitre::Shape;
use seoul_roof::names::keepout::{HUB, LATTICE, NODE, STRUCTURE, class};
use seoul_roof::names::rows::component;
use seoul_roof::ribs::RibKey;
use seoul_roof::ribs::cross::Try;
use seoul_roof::ribs::parts::{RibCounts, rib_id};
use seoul_roof::ribs::pieces::PartKind;
use seoul_roof::ribs::reads::REGISTRY_CELL;
use seoul_roof::ribs::rib::STATION_REACH_SHARE;
use serde_json::Value;

/// A piece end by identity: its rib (lobe, family, index), its run, its piece's place in the run, and whether it is
/// the piece's high end.
type EndId = ((u32, u32, u32), usize, usize, bool);

/// The inner piece ends at a turn that touch nothing, left by the turn's closer rules (`joint::mitre`, the Python's
/// `seoul_roof_ribs_corner`): next to a station whose cap stands on the other piece, the turn's mitre wedge isn't
/// laid, so the gap at this end stays open. Near SKY GATE's corner:
/// - `l1.f0.021` piece 23's low end (station 22) and `l1.f1.013` run 1 piece 6's high end (station 6):
///   `joint::mitre::wedge` gives none (its reach across or its run to N's end plane within `JOINT_TOL`);
/// - `l1.f0.021` piece 30's high end (station 30): `joint::mitre::closers` lays no wedge longer than either piece, and
///   the wedge is longer than piece 30.
const LOOSE_AT_TURNS: [EndId; 3] = [
    ((1, 0, 21), 0, 23, false),
    ((1, 0, 21), 0, 30, true),
    ((1, 1, 13), 1, 6, true),
];

/// An end's identity as printed.
fn end_name(rib: &graph::NodeId, run: usize, k: usize, high: bool) -> String {
    format!("{rib} run {run} piece {k} {}", if high { "high" } else { "low" })
}

/// [`LOOSE_AT_TURNS`] in lobes `lobes`, as printed.
fn pinned(lobes: &[usize]) -> Vec<String> {
    let mut out: Vec<String> = LOOSE_AT_TURNS
        .iter()
        .filter(|((lobe, ..), ..)| lobes.contains(&(*lobe as usize)))
        .map(|&((lobe, family, index), run, k, high)| {
            end_name(&rib_id(RibKey { lobe, family, index }).unwrap(), run, k, high)
        })
        .collect();
    out.sort();
    out
}

fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}

/// A piece's end as a slice `JOINT_TOL` long (`_end_touches`).
fn end_slice(s: &Shape, high: bool, tol: f64) -> Shape {
    let len = s.size[0].min(tol);
    let sign = if high { 1.0 } else { -1.0 };
    Shape {
        c: s.c + s.ex * (sign * (s.size[0] - len) / 2.0),
        size: [len, s.size[1], s.size[2]],
        ..*s
    }
}

/// A box piece's top centre at an end.
fn top_end(s: &Shape, high: bool) -> Vec3 {
    s.c + s.ex * (if high { 1.0 } else { -1.0 } * s.size[0] / 2.0) + s.ey * (s.size[2] / 2.0)
}

/// A part's solid as laid (before its row is put on the output lattice).
fn laid_solid(p: &seoul_roof::ribs::pieces::LatticePart) -> geom::Solid {
    if p.kind.wedge() {
        p.shape.wedge_solid().unwrap()
    } else {
        p.shape.block_solid().unwrap()
    }
}

/// What the run found.
#[derive(Debug, Default)]
struct Found {
    parts: BTreeMap<String, usize>,
    stations: usize,
    ends: usize,
    loose: BTreeMap<String, usize>,
    loose_ends: Vec<String>,
    landed: BTreeMap<String, (usize, usize)>,
    moved: Vec<(f64, String)>,
    in_member: usize,
    rows_in_member: usize,
    offenders: Vec<String>,
    node_in_member: usize,
    nodes_left: usize,
    cross_built: usize,
    cross_tries: usize,
    tries_same: usize,
    tries_first_off: Vec<String>,
    tops: (usize, usize, f64),
    placed: RibCounts,
}

/// One element's pieces in order (keep-out index, shape) and its pieces' end kinds (the face its run's end met, or
/// "station"/"run end").
struct Pieces<'a> {
    owner: &'a graph::NodeId,
    list: Vec<(usize, Shape)>,
    /// Each piece's end kinds (low, high): its run's end face's kind and whether it landed, where it is a run's end.
    kinds: Vec<[String; 2]>,
    /// Each piece's ends' identities (low, high).
    names: Vec<[String; 2]>,
}

/// A rib's pieces' ends' identities (`Pieces::names`).
fn end_names(id: &graph::NodeId, out: &seoul_roof::ribs::parts::RibOut) -> Vec<[String; 2]> {
    out.pieces
        .iter()
        .map(|bp| [false, true].map(|high| end_name(id, bp.run, bp.k, high)))
        .collect()
}

/// A rib's pieces' end kinds (`Pieces::kinds`).
fn end_kinds(out: &seoul_roof::ribs::parts::RibOut) -> Vec<[String; 2]> {
    out.pieces
        .iter()
        .map(|bp| {
            let run: Vec<usize> = out.pieces.iter().filter(|q| q.run == bp.run).map(|q| q.k).collect();
            let kind = |high: bool| {
                let at_end = if high { run.iter().max() } else { run.iter().min() } == Some(&bp.k);
                out.ends
                    .iter()
                    .find(|e| at_end && e.run == bp.run && e.high == high)
                    .map_or("inner or cut".to_owned(), |e| {
                        format!(
                            "{}{}, fill {:?}",
                            e.kind.py_name(),
                            if e.landed { "" } else { " (on its planes)" },
                            e.fill
                        )
                    })
            };
            [kind(false), kind(true)]
        })
        .collect()
}

/// The station joints and the loose ends of an element's pieces (`_stations`, `rib-end-touch`).
fn ends_of(f: &mut Found, p: &Pieces<'_>, all: &Registry, tol: f64, reach: f64, hub: (geom::Vec2, f64)) {
    let mut met = vec![[false; 2]; p.list.len()];
    for w in 0..p.list.len().saturating_sub(1) {
        if (top_end(&p.list[w].1, true) - top_end(&p.list[w + 1].1, false)).length() <= reach {
            f.stations += 1;
            met[w][1] = true;
            met[w + 1][0] = true;
        }
    }
    let classes = [class(STRUCTURE).unwrap(), class(LATTICE).unwrap(), class(NODE).unwrap()];
    for (n, (j, s)) in p.list.iter().enumerate() {
        for (e, high) in [false, true].into_iter().enumerate() {
            if met[n][e] {
                continue;
            }
            f.ends += 1;
            let end = top_end(s, high);
            if (end.plan() - hub.0).length() <= hub.1 {
                continue;
            }
            let slice = end_slice(s, high, tol).block_solid().unwrap();
            let near = all.near(&slice.aabb().unwrap().expand(tol).unwrap(), &classes).unwrap();
            let touches = near.iter().any(|h| {
                if h.keep_out.owner() == p.owner && h.index == *j {
                    return false;
                }
                match proximity(&slice, h.keep_out.solid()).unwrap() {
                    Proximity::Apart(sep) => sep.distance <= tol,
                    Proximity::Overlapping(_) => true,
                }
            });
            if !touches {
                let kind = p.kinds.get(n).map_or("cross piece", |k| k[e].as_str());
                *f.loose.entry(kind.to_owned()).or_insert(0) += 1;
                let name = p.names.get(n).map_or_else(
                    || format!("{} part {j} {}", p.owner, if high { "high" } else { "low" }),
                    |k| k[e].clone(),
                );
                f.loose_ends.push(name);
            }
        }
    }
}

/// Lobe 2 alone (a third of the lattice; the whole runs about three minutes unoptimised).
#[test]
fn a_lobe_holds_the_lattice_rules() {
    holds(&[2]);
}

/// The whole lattice, its figures beside the Python's: run it optimised,
/// `cargo test --release -p seoul-roof --test ribparts_lattice -- --ignored --nocapture`.
#[test]
#[ignore = "the three lobes, about three minutes unoptimised"]
fn the_whole_lattice_holds_its_rules() {
    holds(&[0, 1, 2]);
}

/// Builds `lobes` and asserts the rules (module doc); prints the figures, against the Python's for the whole.
fn holds(lobes: &[usize]) {
    let Some(d) = lattice::dump(true) else { return };
    let i = lattice::inputs(&d, &support::repo());
    let tol = i.joint.tol;
    let reach = i.rules.sec.w * STATION_REACH_SHARE;
    let hub = (
        i.shell.root,
        RoofDims::HUB_CLEAR + i.rules.sec.w / 2.0 + i.rules.sec.h + tol,
    );
    let members = [class(STRUCTURE).unwrap(), class(HUB).unwrap()];
    let nodes = [class(NODE).unwrap()];
    let mut f = Found::default();
    let python_nodes: Vec<&Value> = arr(&d["nodes"]).iter().filter(|n| !n["top"].is_null()).collect();
    for &k in lobes {
        let lobe = lattice::build_lobe(&i, k);
        let mut lists: Vec<&[KeepOut]> = i.reserved.iter().map(Vec::as_slice).collect();
        lists.extend(lobe.nodes.iter().map(|n| n.keep_outs.as_slice()));
        lists.extend(lobe.ribs.iter().map(|r| r.keep_outs.as_slice()));
        lists.push(lobe.cross.keep_outs.as_slice());
        let all = Registry::from_lists(&lists, REGISTRY_CELL).unwrap();
        for n in &lobe.nodes {
            f.nodes_left += n.facts.left_out.len();
            for ko in &n.keep_outs {
                if !violations(ko.solid(), &n.id, &all, &members, tol).unwrap().is_empty() {
                    f.node_in_member += 1;
                }
            }
            for p in &n.rows.parts {
                let m = &n.rows.meta[p.meta as usize - 1];
                *f.parts.entry(m.component.clone()).or_insert(0) += 1;
            }
            for got in &n.facts.nodes {
                let want = python_nodes
                    .iter()
                    .find(|w| w["lobe"].as_u64() == Some(k as u64) && w["number"].as_u64() == Some(got.number as u64));
                if let Some(w) = want {
                    let dt = (got.top - w["top"].as_f64().unwrap()).abs();
                    f.tops.0 += 1;
                    if dt > 1.0 / geom::lattice::MILLI as f64 {
                        f.tops.1 += 1;
                    }
                    f.tops.2 = f.tops.2.max(dt);
                }
            }
        }
        let mut elements = Vec::new();
        for r in &lobe.ribs {
            f.placed = f.placed.plus(r.facts.counts);
            for e in &r.facts.ends {
                let slot = f.landed.entry(e.kind.py_name().to_owned()).or_insert((0, 0));
                slot.0 += 1;
                if !e.landed {
                    slot.1 += 1;
                }
                if let Some(m) = e.moved {
                    let what = format!("{} run {} high {} {}", r.id, e.run, e.high, e.kind.py_name());
                    f.moved.push((m.abs(), what));
                }
            }
            for (j, p) in r.facts.parts.iter().enumerate() {
                *f.parts.entry(p.kind.component().to_owned()).or_insert(0) += 1;
                let ko = &r.keep_outs[j];
                let row_bad = !violations(ko.solid(), &r.id, &all, &members, tol).unwrap().is_empty()
                    || !violations(ko.solid(), &r.id, &all, &nodes, tol).unwrap().is_empty();
                f.rows_in_member += usize::from(row_bad);
                let laid = laid_solid(p);
                let bad = !violations(&laid, &r.id, &all, &members, tol).unwrap().is_empty()
                    || !violations(&laid, &r.id, &all, &nodes, tol).unwrap().is_empty();
                f.in_member += usize::from(bad);
                if bad {
                    let v: Vec<String> = violations(&laid, &r.id, &all, &members, tol)
                        .unwrap()
                        .iter()
                        .chain(&violations(&laid, &r.id, &all, &nodes, tol).unwrap())
                        .map(|v| format!("{} {:?}", v.keep_out.owner(), v.proximity))
                        .collect();
                    f.offenders.push(format!(
                        "{} part {j} ({}) {:?}: {v:?}",
                        r.id,
                        p.kind.component(),
                        p.shape
                    ));
                }
            }
            elements.push(Pieces {
                owner: &r.id,
                list: r
                    .facts
                    .parts
                    .iter()
                    .enumerate()
                    .filter(|(_, p)| p.kind == PartKind::Piece)
                    .map(|(j, p)| (j, p.shape))
                    .collect(),
                kinds: end_kinds(&r.facts),
                names: end_names(&r.id, &r.facts),
            });
        }
        let cross = &lobe.cross;
        f.placed = f.placed.plus(cross.facts.counts);
        let mut offset = 0;
        for (_, parts) in &cross.facts.pieces {
            for (j, p) in parts.iter().enumerate() {
                *f.parts.entry(format!("{} (cross)", p.kind.component())).or_insert(0) += 1;
                let ko = &cross.keep_outs[offset + j];
                let row_bad = !violations(ko.solid(), &cross.id, &all, &members, tol)
                    .unwrap()
                    .is_empty()
                    || !violations(ko.solid(), &cross.id, &all, &nodes, tol).unwrap().is_empty();
                f.rows_in_member += usize::from(row_bad);
                let laid = laid_solid(p);
                let bad = !violations(&laid, &cross.id, &all, &members, tol).unwrap().is_empty()
                    || !violations(&laid, &cross.id, &all, &nodes, tol).unwrap().is_empty();
                f.in_member += usize::from(bad);
                if bad {
                    f.offenders
                        .push(format!("{} part {} ({})", cross.id, offset + j, p.kind.component()));
                }
            }
            elements.push(Pieces {
                owner: &cross.id,
                list: parts
                    .iter()
                    .enumerate()
                    .filter(|(_, p)| p.kind == PartKind::Piece)
                    .map(|(j, p)| (offset + j, p.shape))
                    .collect(),
                kinds: Vec::new(),
                names: Vec::new(),
            });
            offset += parts.len();
        }
        for p in &elements {
            ends_of(&mut f, p, &all, tol, reach, hub);
        }
        f.cross_built += cross.facts.pieces.len();
        f.cross_tries += cross.facts.tries.len();
        let python: Vec<&Value> = arr(&d["cross"])
            .iter()
            .filter(|t| t["lobe"].as_u64() == Some(k as u64))
            .collect();
        let mut first_off = None;
        for (n, got) in cross.facts.tries.iter().enumerate() {
            let what = match got.what {
                Try::Built => "built",
                Try::Left => "left",
                Try::Short => "short",
            };
            let same = python.get(n).is_some_and(|w| {
                w["family"].as_u64() == Some(u64::from(got.rib.family))
                    && w["rib"].as_u64() == Some(u64::from(got.rib.index))
                    && w["index"].as_u64() == Some(u64::from(got.index))
                    && w["what"].as_str() == Some(what)
            });
            if same && first_off.is_none() {
                f.tries_same += 1;
            } else if first_off.is_none() {
                first_off = Some(format!(
                    "lobe {k}: try {} (Rust rib {}.{} {what}, Python {})",
                    n + 1,
                    got.rib.family,
                    got.rib.index,
                    python.get(n).map_or("none".to_owned(), |w| format!(
                        "rib {}.{} {}",
                        w["family"], w["rib"], w["what"]
                    ))
                ));
            }
        }
        f.tries_first_off.extend(first_off);
    }
    if lobes.len() == arr(&d["seats"]).len() {
        print(&f, &d);
    } else {
        println!("lobes {lobes:?}: {f:?}");
    }
    assert_eq!(
        f.in_member, 0,
        "no lattice part in a member, the hub or a node (decisions 7 and 8)"
    );
    assert_eq!(f.node_in_member, 0, "no node part in a member or the hub");
    let mut loose = f.loose_ends.clone();
    loose.sort();
    assert_eq!(
        loose,
        pinned(lobes),
        "every piece end off a station touches a member or a lattice part (rib-end-touch), but the pinned turns"
    );
}

fn print(f: &Found, d: &Value) {
    let (after, holed) = (&d["after"], &d["holed"]);
    println!("the whole lattice: Rust; Python after its resolve pass / after its fin holes");
    for (c, n) in &f.parts {
        let base = c.trim_end_matches(" (cross)");
        if c.ends_with("(cross)") {
            println!("  {c}: {n}");
        } else {
            println!(
                "  {c}: {n}; {} / {}",
                after["components"][base].as_u64().unwrap_or(0),
                holed["components"][base].as_u64().unwrap_or(0)
            );
        }
    }
    let python_rib = after["components"][component::RIB].as_u64().unwrap_or(0);
    println!(
        "  station joints: {}; {} / {} (Python pieces {python_rib})",
        f.stations, after["stations"], holed["stations"]
    );
    println!(
        "  cross pieces: {} of {} tries; {} built; tries as the Python's before the first that differs: {}; {:?}",
        f.cross_built,
        f.cross_tries,
        after["counts"]["diamond-angle cross pieces in uncrossed stretches"],
        f.tries_same,
        f.tries_first_off
    );
    println!(
        "  nodes left out: {} (a part meets a member or the hub); Python {} (its stand-in footprint rule's)",
        f.nodes_left, after["counts"]["nodes left out"]
    );
    println!(
        "  sampled nodes' depth against the Python's: {} compared, {} past a lattice step, worst {:.3e}",
        f.tops.0, f.tops.1, f.tops.2
    );
    println!("  run ends by face kind (ends, not landed on a solid): {:?}", f.landed);
    let mut moved = f.moved.clone();
    moved.sort_by(|a, b| b.0.total_cmp(&a.0));
    let past = moved.iter().filter(|m| m.0 > RoofDims::RIB_W + RoofDims::RIB_H).count();
    println!(
        "  parts-stage cuts against the frames' (same piece): {} ends, {past} moved past the slack (RIB_W + RIB_H); \
         the most: {:?}",
        moved.len(),
        &moved[..moved.len().min(6)]
    );
    println!("  placing: {:?}", f.placed);
    println!(
        "  lattice parts in a member, the hub or a node: {} as laid {:?}, {} as written (rows on the lattice); node \
         parts in a member or the hub: {}",
        f.in_member, f.offenders, f.rows_in_member, f.node_in_member
    );
    let loose: usize = f.loose.values().sum();
    println!(
        "  piece ends off a station: {}, touching nothing within JOINT_TOL: {loose} {:?} {:?}",
        f.ends, f.loose, f.loose_ends
    );
}
