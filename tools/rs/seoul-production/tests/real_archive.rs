//! The rig envelopes on the repo's archive: the members, order and roles, `Exposed`, the raised column tops (beam 002
//! stands on columns 003 and 004), and the graph's nodes giving the same list as the direct computation.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use common::machine_lock::Pool;
use graph::{Executor, Graph};
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{Archive, Frames};
use seoul_production::detail::{CAP_T, HEAD_TOL};
use seoul_production::nodes::{MemberKind, all_id, members, nodes, rig_envelopes, sources};

/// The beam the portal keeps, standing on SKY GATE's two columns.
const BEAM: &str = "rigging.portal_collecting_beam.002";
/// The test pool's size.
const POOL_SIZE: usize = 2;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn load() -> (Archive, Frames) {
    (Archive::load(&repo()).unwrap(), Frames::load(&repo()).unwrap())
}

#[test]
fn the_portal_members_in_python_order() {
    let (archive, frames) = load();
    let m = members(&archive, &frames).unwrap();
    let ids: Vec<&str> = m.iter().map(|m| m.id.as_str()).collect();
    let mut want: Vec<String> = (1..=6).map(|n| format!("rigging.portal_footing.{n:03}")).collect();
    want.extend((1..=6).map(|n| format!("rigging.portal_column.{n:03}")));
    want.push(BEAM.to_owned());
    assert_eq!(ids, want);
    for m in &m {
        if let MemberKind::Column { beams } = &m.kind {
            let on = m.id.ends_with("003") || m.id.ends_with("004");
            assert_eq!(beams.is_empty(), !on, "{}", m.id);
        }
    }
}

#[test]
fn envelopes_mark_sky_gates_members_and_raise_its_columns() {
    let (archive, frames) = load();
    let envs = rig_envelopes(&archive, &frames).unwrap();
    assert_eq!(envs.len(), 6 + 2 * 6 + 1);
    let roles: Vec<RigRole> = envs.iter().map(|e| e.role).collect();
    assert_eq!(roles[6..8], [RigRole::Column, RigRole::ColumnFoot]);
    assert_eq!(roles[18], RigRole::CollectingBeam);
    let exposed: Vec<&str> = envs
        .iter()
        .filter(|e| e.exposed == Some(TowerKey::SkyGate))
        .map(|e| e.id.as_str())
        .collect();
    assert_eq!(
        exposed,
        ["rigging.portal_column.003", "rigging.portal_column.003", BEAM]
    );
    let beam = &envs[18];
    let shaft = |n: &str| {
        envs.iter()
            .find(|e| e.role == RigRole::Column && e.id.ends_with(n))
            .unwrap()
    };
    let beam_top = beam.c.z + beam.s.z / 2.0;
    for n in ["003", "004"] {
        let top = shaft(n).zrange().1;
        // The column's Top is the beam's top flange (the beam envelope's top), rounded to a thousandth.
        assert!((top - (beam_top + CAP_T)).abs() < HEAD_TOL, "column {n} top {top}");
    }
    let plain = shaft("005");
    assert!(plain.zrange().1 < shaft("004").zrange().1);
}

#[test]
fn the_graph_gives_the_same_list() {
    let (archive, frames) = load();
    let datum = datum::Datum::load(&repo()).unwrap();
    let mut g = Graph::new();
    for (id, fp, value) in sources(&archive, &datum).unwrap() {
        g.add_source(id, fp, value).unwrap();
    }
    for n in nodes(&archive, &frames).unwrap() {
        g.add_node(n).unwrap();
    }
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("seoul-production-graph");
    std::fs::create_dir_all(&dir).unwrap();
    let pool = Pool::new(dir.join("pool.lock"), Some(POOL_SIZE), 0).unwrap();
    let report = Executor::new(&pool, None, POOL_SIZE).run(&g, &g.select_all()).unwrap();
    let all: Vec<RigEnvelope> = report.decode(&all_id().unwrap()).unwrap().unwrap();
    assert_eq!(all, rig_envelopes(&archive, &frames).unwrap());
}
