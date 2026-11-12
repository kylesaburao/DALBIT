//! The lowered portal on the repo's archive (the user, "Lower the rig columns"; `seoul_production_portal_test.py`'s
//! rules): the members, order and roles, `Exposed`; `portal_top` agreeing with the Roof's own heights and picking the
//! return's truss as the Python's chord-end distance does; `production.portal-under-rig-top` holding on the envelopes
//! and failing every member raised past it; and the graph's nodes (with the Roof's trusses node) giving the same
//! envelopes and portal rows as the direct computation.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use common::machine_lock::Pool;
use geom::Vec2;
use geom::pymath::dist;
use graph::{Executor, Graph};
use seoul_core::ElementId;
use seoul_core::consts::RoofDims;
use seoul_core::consts::seat::SHOE_MARGIN;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::{archive_object, object_source};
use seoul_production::detail::PRECISION;
use seoul_production::envelope::check_under_rig_top;
use seoul_production::frame::{portal_id, portal_node, portal_rows};
use seoul_production::nodes::{
    MemberKind, all_id, lowered_portal, members, nodes, portal_top_of, rig_envelopes, sources,
};
use seoul_production::portal::{RETURN_COLUMN, portal_box};
use seoul_production::{ElementOut, NodeCtx};
use seoul_roof::primaries::band::{deepest, spine_section, spring_z, truss_for};

/// The beam the portal keeps, standing on SKY GATE's two columns.
const BEAM: &str = "rigging.portal_collecting_beam.002";
/// The test pool's size.
const POOL_SIZE: usize = 2;
/// How far a lowered top may round down from its limit (`TOP_TOL`, `seoul_production_portal_test.py`).
const TOP_TOL: f64 = 2.0 * 1e-3;
/// How far the negative cases raise or lower an envelope (`LIFT`, `seoul_production_portal_test.py`).
const LIFT: f64 = 1.0;
/// The agreement of two computations of one height in a different float order.
const SAME: f64 = 1e-9;

fn top_of(e: &RigEnvelope) -> f64 {
    e.zrange().1
}

#[test]
fn the_portal_members_in_python_order() {
    let (archive, frames, _) = support::load();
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
fn portal_top_is_the_roofs_lowest_underside_and_the_returns_deck() {
    let (archive, frames, trusses) = support::load();
    assert_eq!(TOP_TOL, 2.0 * 10f64.powi(-PRECISION));
    let ret = archive.object(RETURN_COLUMN).unwrap();
    let top = portal_top_of(&frames, &trusses, ret).unwrap();
    let decks: Vec<f64> = trusses
        .iter()
        .map(|t| spring_z(&frames, t, spine_section(t)) + spine_section(t).h / 2.0)
        .collect();
    let sections: Vec<_> = trusses.iter().map(spine_section).collect();
    let under = decks.iter().copied().fold(f64::INFINITY, f64::min) - deepest(&sections);
    assert!(
        (top.rig_top - (under - RoofDims::FIXTURE_CLEAR)).abs() <= SAME,
        "{top:?}"
    );
    let c = portal_box(&frames, ret).unwrap().c;
    let bearing = (c.y - frames.root.y).atan2(c.x - frames.root.x);
    let near = truss_for(&trusses, bearing).unwrap();
    let deck = spring_z(&frames, near, spine_section(near)) + spine_section(near).h / 2.0;
    assert!((top.return_top - (deck + RoofDims::skin_up())).abs() <= SAME, "{top:?}");
    println!("rig_top {:.3} return_top {:.3}", top.rig_top, top.return_top);
}

#[test]
fn the_returns_truss_by_bearing_is_the_pythons_by_chord_end() {
    let (archive, frames, trusses) = support::load();
    let c = portal_box(&frames, archive.object(RETURN_COLUMN).unwrap()).unwrap().c;
    let at = Vec2::new(c.x, c.y);
    let root = Vec2::new(frames.root.x, frames.root.y);
    // The Python's pick: the chord whose nearer end lies nearest the column in plan; its truss is the one through it.
    let mut best: Option<(f64, Vec2)> = None;
    for o in archive.role(RoofDims::ARCHIVE_CHORD) {
        let b = frames.beam(o).unwrap();
        for p in [b.start.plan(), b.end.plan()] {
            if best.is_none_or(|(d, _)| dist(p, at) < d) {
                best = Some((dist(p, at), p));
            }
        }
    }
    let (_, end) = best.unwrap();
    let chord_bearing = (end.y - root.y).atan2(end.x - root.x);
    let by_chord = RoofDims::nearest_truss(&trusses, chord_bearing).unwrap();
    let by_bearing = RoofDims::nearest_truss(&trusses, (c.y - root.y).atan2(c.x - root.x)).unwrap();
    assert_eq!(trusses.len(), 3);
    assert_eq!(by_chord, by_bearing);
}

#[test]
fn the_portal_stands_under_rig_top_and_the_rule_catches_a_raise() {
    let (archive, frames, trusses) = support::load();
    let top = portal_top_of(&frames, &trusses, archive.object(RETURN_COLUMN).unwrap()).unwrap();
    let envs = rig_envelopes(&archive, &frames, &trusses).unwrap();
    assert_eq!(envs.len(), 6 + 2 * 6 + 1);
    let exposed: Vec<&str> = envs
        .iter()
        .filter(|e| e.exposed == Some(TowerKey::SkyGate))
        .map(|e| e.id.as_str())
        .collect();
    assert_eq!(exposed, [RETURN_COLUMN, RETURN_COLUMN, BEAM]);
    let capped: Vec<&RigEnvelope> = envs
        .iter()
        .filter(|e| e.role == RigRole::Column && e.id != RETURN_COLUMN)
        .collect();
    assert_eq!(capped.len(), 5);
    for e in &capped {
        assert!(
            top_of(e) <= top.rig_top && top_of(e) >= top.rig_top - TOP_TOL,
            "{} {}",
            e.id,
            top_of(e)
        );
    }
    let beam = envs.iter().find(|e| e.role == RigRole::CollectingBeam).unwrap();
    assert!(top_of(beam) <= top.rig_top);
    let ret = envs
        .iter()
        .find(|e| e.role == RigRole::Column && e.id == RETURN_COLUMN)
        .unwrap();
    assert!((top_of(ret) - top.return_top).abs() <= TOP_TOL);
    assert!(top_of(ret) >= top.return_top - RoofDims::skin_up() + SHOE_MARGIN);
    let moved = |e: &RigEnvelope, dz: f64| {
        let mut m = e.clone();
        m.c.z += dz;
        m
    };
    for e in envs
        .iter()
        .filter(|e| matches!(e.role, RigRole::Column | RigRole::CollectingBeam))
    {
        assert!(check_under_rig_top(&[moved(e, LIFT)], &top).is_err(), "{} raised", e.id);
    }
    assert!(check_under_rig_top(&[moved(ret, -LIFT)], &top).is_err());
}

#[test]
fn the_graph_gives_the_same_envelopes_and_rows() {
    let (archive, frames, trusses) = support::load();
    let repo = support::repo();
    let datum = datum::Datum::load(&repo).unwrap();
    let mut g = Graph::new();
    for (id, fp, value) in sources(&archive, &datum).unwrap() {
        g.add_source(id, fp, value).unwrap();
    }
    let chords = archive.role(RoofDims::ARCHIVE_CHORD);
    let chord_ids: Vec<_> = chords.iter().map(|o| archive_object(&o.id).unwrap()).collect();
    for o in chords {
        let (id, fp, value) = object_source(o).unwrap();
        g.add_source(id, fp, value).unwrap();
    }
    let roof = seoul_roof::NodeCtx::new().unwrap();
    g.add_node(seoul_roof::primaries::trusses_node(&roof, &chord_ids).unwrap())
        .unwrap();
    for n in nodes(&archive, &frames).unwrap() {
        g.add_node(n).unwrap();
    }
    let ctx = NodeCtx::new().unwrap();
    let ms = members(&archive, &frames).unwrap();
    for m in &ms {
        g.add_node(portal_node(&ctx, &m.id).unwrap()).unwrap();
    }
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("seoul-production-graph");
    std::fs::create_dir_all(&dir).unwrap();
    let pool = Pool::new(dir.join("pool.lock"), Some(POOL_SIZE), 0).unwrap();
    let report = Executor::new(&pool, None, POOL_SIZE).run(&g, &g.select_all()).unwrap();
    let all: Vec<RigEnvelope> = report.decode(&all_id().unwrap()).unwrap().unwrap();
    assert_eq!(all, rig_envelopes(&archive, &frames, &trusses).unwrap());
    let top = portal_top_of(&frames, &trusses, archive.object(RETURN_COLUMN).unwrap()).unwrap();
    for (m, row) in ms.iter().zip(lowered_portal(&archive, &frames, &top).unwrap()) {
        let id = portal_id(&m.id).unwrap();
        let got: ElementOut<()> = report.decode(&id).unwrap().unwrap();
        let want = portal_rows(ElementId::new(id.as_str()).unwrap(), &row).unwrap();
        assert_eq!(got, want, "{}", m.id);
    }
}
