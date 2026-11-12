//! Package S8b's checks: the table (every live `site.*` row has its function and its tier in `seoul.tiers`), the Stage A
//! build (every check run over the repo's Site, `support/site_run.rs`; every blocking check passes), and the negative
//! cases, each built by moving one fact of the real build so its check fails. Prints the report
//! (`cargo test -p seoul-site --test checks -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/site_run.rs"]
mod site_run;

use std::collections::BTreeSet;
use std::sync::OnceLock;

use ::checks::Verdict;
use kit::Kit;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_site::checks::outcome::{SiteOutcome, check_id, report, tier_table};
use seoul_site::checks::run::{RUNS, run_plan};
use seoul_site::checks::subject::{Placed, Subject};
use seoul_site::checks::{CHECKS, Form, main_id, plan};
use seoul_site::primaries::view::SiteView;

/// The real build's view, `COPLANAR_SET` and placers.
struct Real {
    view: SiteView,
    set: f64,
    placed: Vec<Placed>,
}

fn real() -> &'static Real {
    static REAL: OnceLock<Real> = OnceLock::new();
    REAL.get_or_init(|| {
        let b = site_run::build();
        let kit = Kit::load(&site_run::repo()).unwrap();
        Real {
            view: b.site_view().unwrap(),
            set: kit.number(&COPLANAR_SET_PATH).unwrap(),
            placed: b.elements().unwrap(),
        }
    })
}

fn outcomes() -> &'static [SiteOutcome] {
    static OUT: OnceLock<Vec<SiteOutcome>> = OnceLock::new();
    OUT.get_or_init(|| {
        let r = real();
        let ids: Vec<_> = r.placed.iter().map(|(id, _)| id.clone()).collect();
        let p = plan(&TowerKey::ALL, &ids).unwrap();
        run_plan(&p, &r.view, r.set, &r.placed).unwrap()
    })
}

#[test]
fn every_live_row_has_its_function_and_its_tier() {
    let table = tier_table(&site_run::repo()).unwrap();
    let mut live = 0;
    for c in &CHECKS {
        let id = ::checks::CheckId::new(&check_id(c.id)).unwrap();
        if c.form == Form::Retired {
            assert!(table.retired_line(&id).is_some(), "{} isn't retired in the table", c.id);
            continue;
        }
        live += 1;
        assert!(table.checks().any(|(k, _)| *k == id), "{} has no tier", c.id);
        let has = RUNS.iter().any(|(k, _)| *k == c.id);
        assert_eq!(has, c.form != Form::P, "{}: a function iff it isn't P", c.id);
    }
    assert_eq!(live, 38);
    let ids: BTreeSet<&str> = RUNS.iter().map(|(k, _)| *k).collect();
    assert_eq!(ids.len(), RUNS.len());
}

#[test]
fn every_blocking_check_passes_on_the_stage_a_build() {
    let table = tier_table(&site_run::repo()).unwrap();
    let r = report(&table, outcomes()).unwrap();
    for line in r.lines() {
        println!("{line}");
    }
    let mut blocked = Vec::new();
    for o in outcomes() {
        if r.verdict(&o.outcome().unwrap()).unwrap() == Verdict::Fail {
            blocked.push(format!("{} {}: {}", o.check, o.element, o.message));
        }
    }
    assert!(blocked.is_empty(), "blocking failures: {blocked:#?}");
}

/// Check `id` on `element` over `view` and `placed`.
fn run(id: &str, element: &graph::NodeId, view: &SiteView, placed: &[Placed]) -> Vec<SiteOutcome> {
    let s = Subject {
        view,
        set: real().set,
        element,
        placed,
    };
    RUNS.iter().find(|(k, _)| *k == id).unwrap().1(&s).unwrap()
}

/// Whether check `id` fails on `element` over the moved facts.
fn fails(id: &str, element: &graph::NodeId, view: &SiteView, placed: &[Placed]) -> bool {
    let out = run(id, element, view, placed);
    assert!(!out.is_empty(), "{id} gave no outcome");
    out.iter().any(|o| !o.passed)
}

#[test]
fn a_main_check_is_named_for_its_own_node() {
    let me = main_id("no_holes").unwrap();
    assert!(me.as_str().ends_with("no_holes.main"));
}

/// The real view, moved by `f`.
fn moved(f: impl FnOnce(&mut SiteView)) -> SiteView {
    let mut v = real().view.clone();
    f(&mut v);
    v
}

/// The real placers, moved by `f`.
fn placed_moved(f: impl FnMut(&mut Placed)) -> Vec<Placed> {
    let mut p = real().placed.clone();
    p.iter_mut().for_each(f);
    p
}

/// The first placer of `kind`.
fn first(kind: &str) -> graph::NodeId {
    real()
        .placed
        .iter()
        .find(|(id, _)| id.kind() == kind)
        .unwrap()
        .0
        .clone()
}

/// The east tower's footprint bounds.
fn east_box(v: &SiteView) -> [f64; 4] {
    seoul_site::checks::geo::footprint_bounds(v, v.sides.east).unwrap()
}

#[test]
fn each_primary_check_fails_when_its_fact_moves() {
    let r = real();
    let frame = seoul_site::primaries::frame::id().unwrap();
    let block = seoul_site::inputs::district_block::id().unwrap();
    let ramp = seoul_site::primaries::opening::id(seoul_site::names::ids::RAMP).unwrap();
    let plate = seoul_site::primaries::plate::id().unwrap();
    let yard = first("yard");
    let p = &r.placed;
    for id in ["road_leg_setback", "road_t_room", "ramp_carriageway"] {
        let v = moved(|v| v.facts.block.service_road.half += 500.0);
        let at = if id == "ramp_carriageway" { &ramp } else { &frame };
        assert!(fails(id, at, &v, p), "{id}");
    }
    let v = moved(|v| v.facts.archive.prism_slot[2] = v.facts.block.service_road.legs[0].x);
    assert!(fails("road_west_curb", &frame, &v, p));
    let v = moved(|v| v.facts.frame.north_walk = v.facts.archive.root.y + v.drum_r);
    assert!(fails("north_promenade", &frame, &v, p));
    let v = moved(|v| v.facts.frame.heads[0].door = None);
    assert!(fails("heads_door_face", &frame, &v, p));
    let v = moved(|v| v.ramp = east_box(v));
    assert!(fails("ramp_setback", &ramp, &v, p));
    let v = moved(|v| v.ramp = [v.ramp[0], v.ramp[1], v.ramp[0] + 400.0, v.ramp[1] + 10.0]);
    assert!(fails("ramp_orientation", &ramp, &v, p));
    let v = moved(|v| v.facts.openings.retain(|o| o.as_ref().is_none_or(|o| o.key != "ramp")));
    assert!(fails("ramp_fallback_warn", &ramp, &v, p));
    let v = moved(|v| v.facts.block.yard = east_box(v));
    for (id, at) in [
        ("yard_setback", &yard),
        ("yard_no_place", &block),
        ("yard_clear_development", &yard),
    ] {
        assert!(fails(id, at, &v, p), "{id}");
    }
    let v = moved(|v| {
        let c = v.root;
        v.facts.block.yard = [c.x - 1.0, c.y - 1.0, c.x + 1.0, c.y + 1.0];
    });
    assert!(fails("yard_outside_disc", &yard, &v, p));
    let v = moved(|v| {
        let f = v.facts.archive.footings[0][0];
        v.facts.block.yard = [f.x - 1.0, f.y - 1.0, f.x + 1.0, f.y + 1.0];
    });
    assert!(fails("yard_clear_footings", &yard, &v, p));
    let v = moved(|v| v.facts.block.yard[1] -= 200.0);
    assert!(fails("yard_clear_east_leg", &block, &v, p));
    let v = moved(|v| v.facts.block.yard[2] += 5000.0);
    assert!(fails("yard_on_plate", &block, &v, p));
    let v = moved(|v| v.facts.block.yard = v.ramp);
    assert!(fails("yard_beside_ramp", &yard, &v, p));
    let v = moved(|v| v.facts.block.boulevard_end_x += 5.0);
    assert!(fails("boulevard_end", &block, &v, p));
    let v = moved(|v| v.facts.block.boulevard_y += 1.0);
    assert!(fails("daero_centre", &block, &v, p));
    let v = moved(|v| v.facts.plate.push(v.facts.district.roadways[0]));
    assert!(fails("plate_cuts_roads", &plate, &v, p));
}

#[test]
fn a_lost_head_is_noted_and_passes() {
    let head = seoul_site::primaries::head::id(seoul_site::names::ids::NE_STAIR).unwrap();
    let v = moved(|v| v.heads.clear());
    let out = run("heads_on_site", &head, &v, &real().placed);
    assert!(out[0].passed && out[0].message.contains("INFO"));
}

#[test]
fn each_placer_check_fails_when_its_rows_move() {
    let r = real();
    let p = &r.placed;
    let plaza = first("plaza");
    let v = moved(|v| v.district_boxes.push([-1e5, -1e5, 1e5, 1e5]));
    assert!(fails("no_overlap_owners", &plaza, &v, p));
    let v = moved(|v| v.facts.frame.bounds = [0.0, 0.0, 1.0, 1.0]);
    let v = moved_from(v, |v| v.facts.frame.east = None);
    assert!(fails("within_bounds", &plaza, &v, p));
    let lamps = first("path_lamps");
    let root = r.view.root;
    let q = placed_moved(|(_, o)| o.facts.pieces.iter_mut().for_each(|pc| pc.at = [root.x, root.y, 0.0]));
    assert!(fails("piece_reach", &lamps, &r.view, &q));
    let footpath = first("footpath");
    let q = placed_moved(|(_, o)| o.facts.paths.iter_mut().for_each(|pa| pa.width = 1.0));
    assert!(fails("path_widths", &footpath, &r.view, &q));
    let q = placed_moved(|(_, o)| {
        o.facts.lost.push(seoul_site::facts::Lost {
            name: "link".to_owned(),
            why: "moved".to_owned(),
        });
    });
    assert!(fails("links_built", &footpath, &r.view, &q));
    let frames = first("frames");
    let q = placed_moved(|(_, o)| o.facts.frames.clear());
    assert!(fails("kerbs", &frames, &r.view, &q));
    let bare = placed_moved(|(_, o)| o.facts.tops.clear());
    for id in ["exit_route_plaza", "exit_route_tower"] {
        let hit = r
            .placed
            .iter()
            .filter(|(e, _)| e.kind() == "exit")
            .any(|(e, _)| fails_or_none(id, e, &r.view, &bare));
        assert!(hit, "{id}");
    }
    let approach = first("approach");
    assert!(fails("goods_lift_door_approach", &approach, &r.view, &bare));
}

/// Whether check `id` fails on `element` (no outcome counts as not failing).
fn fails_or_none(id: &str, element: &graph::NodeId, view: &SiteView, placed: &[Placed]) -> bool {
    run(id, element, view, placed).iter().any(|o| !o.passed)
}

/// `v` moved by `f`.
fn moved_from(mut v: SiteView, f: impl FnOnce(&mut SiteView)) -> SiteView {
    f(&mut v);
    v
}

#[test]
fn each_section_check_fails_when_its_inputs_move() {
    let r = real();
    let at = |id: &str| main_id(id).unwrap();
    let bare = placed_moved(|(_, o)| o.facts.tops.clear());
    assert!(fails("no_holes", &at("no_holes"), &r.view, &bare));
    assert!(fails("walk_reach", &at("walk_reach"), &r.view, &bare));
    let open = placed_moved(|(_, o)| o.facts.bases.clear());
    assert!(fails("cut_closed_below", &at("cut_closed_below"), &r.view, &open));
    let v = moved(|v| v.facts.archive.footing_top = 100.0);
    assert!(fails("over_footings", &at("over_footings"), &v, &r.placed));
    let v = moved(|v| v.facts.district.ground_t = -100.0);
    assert!(fails("underside_height", &at("underside_height"), &v, &r.placed));
}

#[test]
fn each_page_check_fails_on_a_moved_page() {
    use seoul_site::checks::page::{chunk_parts, part_count, tables_fresh};
    let r = real();
    let mut whole = r
        .placed
        .iter()
        .find(|(_, o)| !o.rows.parts.is_empty())
        .unwrap()
        .1
        .rows
        .clone();
    whole.parts.truncate(seoul_core::assemble::ledger::CHUNK);
    assert!(chunk_parts(&whole).unwrap().passed);
    let mut root = whole.clone();
    root.parts[0].model = seoul_core::rows::Ref::None;
    assert!(!chunk_parts(&root).unwrap().passed);
    let mut big = whole.clone();
    let one = big.parts[0].clone();
    big.parts = vec![one; seoul_core::assemble::ledger::CHUNK + 1];
    assert!(!chunk_parts(&big).unwrap().passed);
    let tree = seoul_site::facts::PieceRow {
        kind: seoul_site::pieces::kinds::TREE.to_owned(),
        at: [0.0; 3],
        yaw: 0.0,
        seed: 0,
    };
    assert!(part_count(&whole, std::slice::from_ref(&tree)).unwrap().passed);
    assert!(
        !part_count(&whole, &vec![tree; seoul_site::consts::checks::BUDGET_TOP])
            .unwrap()
            .passed
    );
    assert!(tables_fresh(&whole, std::slice::from_ref(&whole)).unwrap().passed);
    let mut less = whole.clone();
    less.parts.pop();
    assert!(!tables_fresh(&less, std::slice::from_ref(&whole)).unwrap().passed);
}

#[test]
fn the_check_nodes_give_the_graph_free_outcomes() {
    let b = site_run::build();
    let ids: Vec<_> = real().placed.iter().map(|(id, _)| id.clone()).collect();
    let p = plan(&TowerKey::ALL, &ids).unwrap();
    let mut got = Vec::new();
    for c in &p.element_checks {
        let id = seoul_site::checks::id(&c.check, &c.element).unwrap();
        got.extend(b.get::<seoul_site::ElementOut<Vec<SiteOutcome>>>(&id).unwrap().facts);
    }
    for c in &p.main_checks {
        got.extend(
            b.get::<seoul_site::ElementOut<Vec<SiteOutcome>>>(&main_id(&c.check).unwrap())
                .unwrap()
                .facts,
        );
    }
    assert_eq!(got, outcomes());
}

#[test]
fn the_page_precision_bounds_hold_only_their_rounding() {
    let r = real();
    let walk = r
        .placed
        .iter()
        .find(|(id, _)| id.kind() == "walk" && id.key() == TowerKey::Gust.key())
        .unwrap();
    assert!(!fails("no_overlap_owners", &walk.0, &r.view, &r.placed));
    // Gust's footprint moved a few lattice steps toward its walk: the flush parts now overlap it past the bound.
    let k = r.view.towers.iter().position(|t| *t == TowerKey::Gust).unwrap();
    let v = moved(|v| {
        let part = &v.foundation_parts[k][0];
        let c = seoul_site::primaries::view::poly_center(part);
        let w = walk.1.rows.parts[26].centre_f64();
        let d = geom::Vec2::new(w[0] - c.x, w[1] - c.y);
        let step = d * (0.02 / d.length());
        for p in &mut v.foundation_parts[k] {
            p.iter_mut().for_each(|q| *q += step);
        }
    });
    assert!(fails("no_overlap_owners", &walk.0, &v, &r.placed));
    // The site walk on the TruckRamp's edge moved one DistrictPlan step into it.
    let plate = seoul_site::primaries::plate::id().unwrap();
    let v = moved(|v| {
        let ramp = v.ramp;
        let w = v
            .facts
            .district
            .site_walks
            .iter_mut()
            .find(|w| (w[3] - ramp[1]).abs() < 0.01 && w[0] < ramp[2] && w[2] > ramp[0])
            .unwrap();
        w[3] += 0.01;
    });
    assert!(fails("plate_cuts_roads", &plate, &v, &r.placed));
}
