//! The edges' rules on the oracle's Shell (`tests/fixtures/edges.json`'s seats) and their constants:
//! - the drift test of `edges::consts::DATUMS` (each Python statement still assigns what the Rust holds);
//! - rule A8: each springing length is the tangent from its station to the circle of radius `EDGE_H / 2` about the end
//!   plate's top inner edge (the start half the depth under the top, square to the length; the station on its line);
//! - the nodes: each edge kind built from encoded inputs, as the graph runs it, reserving every part it lays as
//!   `structure` (the spine lights none), its facts the plan's; a mouth (the arrival's too) then reserves its trim as
//!   `mouth-trim` and the space under each line light as `line-front`, after its `structure` entries.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod edges_dump;
mod support;

use std::collections::BTreeMap;
use std::fs;
use std::sync::Arc;

use geom::{Vec2, Vec3};
use graph::{BuildInputs, InputId, encode};
use kit::Kit;
use pysource::PySource;
use seoul_core::consts::{PyValue, RoofDims};
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::{EndFrame, LineBand, MouthPlan, MouthTrim, SpineCurve};
use seoul_core::keepouts::{self, LINE_FRONT, MOUTH_TRIM};
use seoul_core::rows::geometry::solid_of;
use seoul_core::rows::schema::{Cell, RowKey};
use seoul_core::rows::value::Ref;
use seoul_core::sources::kit_path;
use seoul_core::{ElementId, ElementRows};
use seoul_roof::ElementOut;
use seoul_roof::edges::consts::{DATUMS, KIT_PATHS};
use seoul_roof::edges::frames::{Role, tangent};
use seoul_roof::edges::vecs::{dot, unit, up_of};
use seoul_roof::edges::{self, end_frames_id};
use seoul_roof::names::keepout::{STRUCTURE, structure_keep_outs};
use seoul_roof::names::kinds::SPINE_CURVE;
use seoul_roof::names::rows::{component, model};
use seoul_roof::primaries::{shell_id, tower_kind_id};
use seoul_roofshell::ShellEval;
use serde::Serialize;
use serde_json::Value;

const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/edges.json");
use edges_dump::PARITY as RULE_TOL;

fn dump() -> Value {
    serde_json::from_str(&fs::read_to_string(FIXTURE).unwrap()).unwrap()
}

#[test]
fn every_edges_datum_matches_its_python() {
    let src = PySource::load(&support::repo(), edges::consts::EDGES_PY).unwrap();
    let squeeze = |t: &str| t.split_whitespace().collect::<String>();
    for d in DATUMS {
        let st = src.statement(d.name).unwrap_or_else(|e| panic!("{e}"));
        let text = src.expr(d.name).unwrap_or_else(|e| panic!("{e}"));
        let ok = match d.value {
            PyValue::Float(v) => text.trim().parse::<f64>().ok() == Some(v),
            PyValue::Int(v) => text.trim().parse::<i64>().ok() == Some(v),
            PyValue::Str(s) => text.trim().trim_matches('"') == s && text.trim().starts_with('"'),
            PyValue::Expr(e) => squeeze(&text) == squeeze(e),
            other => panic!(
                "{}: an edges datum is a float, a string or an expression, not {other:?}",
                d.name
            ),
        };
        assert!(ok, "{}: the Python assigns {text}", d.name);
        if st.line != d.line {
            println!("edges: {} moved to {}:{} (cited {})", d.name, d.file, st.line, d.line);
        }
    }
}

#[test]
fn every_springing_length_is_the_tangent_to_its_plate_edge() {
    let d = dump();
    let s = edges_dump::shell(&d);
    let shoes = edges_dump::shoes(&d);
    let kit = kit();
    let h = RoofDims::EDGE_H / 2.0;
    let mut seen = 0;
    for k in 0..s.seats.len() {
        let m = if s.return_edge(k).is_some() {
            edges::arrival::arrival(&s, k, &shoes, &kit).unwrap().0
        } else {
            edges::mouth::mouth(&s, k, &shoes, &kit).unwrap()
        };
        // The beam's axis: the first end's face, its start, its station, ..., the far end's station, its start, face.
        let n = m.beam.len();
        for (e, start, station) in [
            (&m.ends[0], m.beam[1], m.beam[2]),
            (&m.ends[1], m.beam[n - 2], m.beam[n - 3]),
        ] {
            let top = e.wedges[0].u;
            let u = unit(station - start, "the length").unwrap();
            let off = top - start;
            assert!(
                (off.length() - h).abs() <= RULE_TOL,
                "{} {:?}: the start {} off the top",
                m.name,
                e.role,
                off.length()
            );
            assert!(
                dot(off, u).abs() <= RULE_TOL,
                "{} {:?}: the start not square under the top",
                m.name,
                e.role
            );
            let up = up_of(u).unwrap();
            assert!(
                (start + up * h - top).length() <= RULE_TOL,
                "{} {:?}: the top not above the length",
                m.name,
                e.role
            );
            assert!(u.z > 0.0, "{} {:?}: the length falls from its spring", m.name, e.role);
            seen += 1;
        }
    }
    assert_eq!(seen, 2 * s.seats.len());
}

#[test]
fn a_station_within_half_the_depth_of_the_top_has_no_tangent() {
    let top = Vec3::new(0.0, 0.0, 10.0);
    let along = Vec2::new(1.0, 0.0);
    assert!(tangent(top, Vec3::new(3.0, 0.0, 10.0), along, 6.0).is_none());
    let u = tangent(top, Vec3::new(30.0, 0.0, 10.0), along, 6.0).unwrap();
    assert!((u.z - 0.2).abs() < 1e-15 && u.x > 0.0, "{u:?}");
}

fn kit() -> edges::consts::EdgeKit {
    let k = Kit::load(&support::repo()).unwrap();
    let [joint_tol, coplanar_set, joint_section, joint_aspect, coplanar_tol] = KIT_PATHS.map(|p| k.number(p).unwrap());
    edges::consts::EdgeKit {
        joint_tol,
        coplanar_set,
        joint_section,
        joint_aspect,
        coplanar_tol,
    }
}

fn out<F: Serialize>(kind: &str, key: &str, facts: F) -> Arc<[u8]> {
    let rows = ElementRows::new(ElementId::of("roof", kind, key).unwrap());
    let o = ElementOut {
        rows,
        keep_outs: Vec::new(),
        facts,
        layout: (),
    };
    Arc::from(encode(&o).unwrap().into_bytes())
}

/// The inputs every edge node may read: the shell, the end frames, the spine curves and the Kit values.
fn inputs(s: &ShellData, frames: &[[EndFrame; 2]], curves: &[SpineCurve]) -> BuildInputs {
    let k = Kit::load(&support::repo()).unwrap();
    let mut v: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
    v.insert(InputId::Node(shell_id().unwrap()), out("shell", "main", s.clone()));
    v.insert(
        InputId::Node(end_frames_id().unwrap()),
        out("end_frames", "main", frames.to_vec()),
    );
    for c in curves {
        let id = tower_kind_id(SPINE_CURVE, c.tower).unwrap();
        v.insert(InputId::Node(id), out(SPINE_CURVE, c.tower.key(), c.clone()));
    }
    for p in KIT_PATHS {
        let bytes = encode(&k.number(p).unwrap()).unwrap().into_bytes();
        v.insert(InputId::Source(kit_path(p).unwrap()), Arc::from(bytes));
    }
    BuildInputs::new(v)
}

fn reserved_each_part<F>(o: &ElementOut<F>) {
    assert!(!o.rows.parts.is_empty());
    assert_eq!(o.keep_outs.len(), o.rows.parts.len());
    assert!(o.keep_outs.iter().all(|k| k.class().as_str() == STRUCTURE));
}

/// A mouth node's keep-outs: first its `structure` entries, exactly one a part at the part's index; then the mouth
/// model's light line, fills and housings (in that order, each in row order) as `mouth-trim` grown by `LINE_REVEAL`;
/// then each Soffit-lit strip's front as `line-front`, and nothing else. Its trim's beam is every other row of the
/// mouth's model, so the two partition the model's rows.
fn reserved_mouth<F>(o: &ElementOut<F>, t: &MouthTrim, k: usize) {
    let kit = kit();
    let n = o.rows.parts.len();
    assert!(n > 0 && o.keep_outs.len() > n);
    let owner = o.keep_outs[0].owner();
    assert_eq!(o.keep_outs[..n], structure_keep_outs(owner, &o.rows).unwrap()[..]);
    assert_eq!(t.k as usize, k);
    let at = o
        .rows
        .models
        .iter()
        .position(|m| m.name.starts_with(model::MOUTH))
        .unwrap();
    let mine = Ref::Local(u32::try_from(at + 1).unwrap());
    let lit: Vec<u32> = o
        .rows
        .rows(RowKey::Lights)
        .iter()
        .filter_map(|l| match (&l[0], &l[2]) {
            (Cell::Ref(Ref::Local(i)), Cell::Str(face)) if face == edges::consts::LINE_LIGHT_FACE => Some(*i),
            _ => None,
        })
        .collect();
    let comp = |i: usize| o.rows.meta[o.rows.parts[i].meta as usize - 1].component.clone();
    let rows: Vec<usize> = (0..n).filter(|&i| o.rows.parts[i].model == mine).collect();
    let of = |c: &str| rows.iter().copied().filter(|&i| comp(i) == c).collect::<Vec<_>>();
    let (line, fill, ups) = (
        of(component::LIGHT_LINE),
        of(component::LIGHT_FILL),
        of(component::UPLIGHT),
    );
    let beam: Vec<usize> = rows
        .iter()
        .copied()
        .filter(|&i| edges::trim::BEAM_COMPONENTS.contains(&comp(i).as_str()))
        .collect();
    assert_eq!(t.beam, beam);
    assert_eq!(beam.len() + line.len() + fill.len() + ups.len(), rows.len());
    assert_eq!(
        (t.line.len(), t.line_fill.len(), t.housings.len()),
        (line.len(), fill.len(), ups.len())
    );
    let lit_line: Vec<usize> = line
        .iter()
        .enumerate()
        .filter(|(_, i)| lit.contains(&u32::try_from(**i + 1).unwrap()))
        .map(|(q, _)| q)
        .collect();
    assert!(!lit_line.is_empty());
    assert_eq!(t.soffit_lit, lit_line);
    let rest = &o.keep_outs[n..];
    let trim_rows: Vec<usize> = [line.clone(), fill, ups].concat();
    assert_eq!(rest.len(), trim_rows.len() + lit_line.len());
    for (e, &i) in rest.iter().zip(&trim_rows) {
        assert_eq!(e.class().as_str(), MOUTH_TRIM);
        let want = keepout::KeepOut::inflated(
            owner.clone(),
            e.class().clone(),
            &solid_of(&o.rows.parts[i]).unwrap(),
            keepout::Clearance::new(keepouts::row(MOUTH_TRIM).unwrap().clearance, kit.line_reveal()).unwrap(),
        )
        .unwrap();
        assert_eq!(*e, want);
    }
    for (e, &q) in rest[trim_rows.len()..].iter().zip(&lit_line) {
        assert_eq!(e.class().as_str(), LINE_FRONT);
        let front = edges::trim::front(&o.rows.parts[line[q]]).unwrap();
        let built_swept = keepout::Clearance::new(keepouts::row(LINE_FRONT).unwrap().clearance, 0.0).unwrap();
        let want = keepout::KeepOut::inflated(owner.clone(), e.class().clone(), &front, built_swept).unwrap();
        assert_eq!(*e, want);
    }
}

#[test]
fn each_edge_node_builds_from_its_inputs() {
    let d = dump();
    let s = edges_dump::shell(&d);
    let curves = edges_dump::curves(&d);
    let frames = edges::build_end_frames(&inputs(&s, &[], &curves)).unwrap();
    assert_eq!(frames.facts.len(), s.seats.len());
    assert!(frames.rows.parts.is_empty() && frames.keep_outs.is_empty());
    let all = inputs(&s, &frames.facts, &curves);
    let n = s.seats.len();
    let mut arrivals = 0;
    for k in 0..n {
        let ab = [s.seats[k].key, s.seats[(k + 1) % n].key];
        if s.return_edge(k).is_some() {
            let o: ElementOut<(MouthPlan, LineBand, MouthTrim)> = edges::build_arrival(&all, ab).unwrap();
            reserved_mouth(&o, &o.facts.2, k);
            assert_eq!(o.rows.models.len(), 2);
            assert_eq!(o.facts.0.stations.len(), o.facts.0.joints.len());
            assert_eq!(o.facts.1.polygon.len(), 4);
            assert!(
                edges::build_mouth(&all, ab).is_err(),
                "the arrival mouth is not a plain mouth"
            );
            arrivals += 1;
        } else {
            let o = edges::build_mouth(&all, ab).unwrap();
            reserved_mouth(&o, &o.facts.1, k);
            let plan = &o.facts.0;
            assert_eq!(plan.ends[0].side, seoul_core::facts::mouth::EndSide::Left);
            assert_eq!(plan.stations.len(), plan.joints.len());
            assert_eq!(plan.lengths.len(), plan.joints.len() + 1);
        }
    }
    assert_eq!(arrivals, s.returns.len());
    for seat in &s.seats {
        reserved_each_part(&edges::build_tower_edge(&all, seat.key).unwrap());
        let lights = edges::build_spine_lights(&all, seat.key).unwrap();
        assert!(!lights.rows.parts.is_empty() && lights.keep_outs.is_empty());
    }
    assert_ne!(Role::Meet.side(), seoul_core::facts::mouth::EndSide::Left);
}
