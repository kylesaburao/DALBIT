//! G3's tests: the towers' ground level and stops (brief 64 package G3; the plan's section 8), on the three towers as
//! the port builds them (each from its fixture's `seedStart`, placed on its site), with the places kept from today's
//! towers read from the committed Towers pages, and the lift lobby's values and the storey rule's from their homes. Run with
//! `cargo test -p seoul-facades --test game_ground`; the walk test is slow unoptimised (a test opt-level shortens it).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod support;

use std::collections::BTreeMap;
use std::sync::OnceLock;

use geom::frame::{Frame, RowAngles};
use geom::{Vec2, Vec3};
use kit::Kit;
use pysource::PySource;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar};
use seoul_facades::checks::{Values, row_solid};
use seoul_facades::game::fitout::hall_via;
use seoul_facades::game::ground::check::{self, is_junction_glow, is_plinth, walks};
use seoul_facades::game::ground::places::{self, Places};
use seoul_facades::game::ground::{
    Ground, Inputs, M_LIFT, StoreyRule, StudyChange, WALK_CORE, WALK_LEG, WALK_PARK, Walk, layout,
};
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, PartRow, Placement, lower_sampled};
use seoul_facades::names::{ElementId, ElementKind, Mat, StudyTower};
use seoul_facades::study::gate::build_gate;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::{SiteData, StadiumBay};
use seoul_facades::study::{PieceTag, Prim, Tagged, Tower};
use support::{meta, parity, read_json, tower_fixture};

/// The context plan (M_PER_STUD, ALTITUDE_M) and the Towers pages' folder.
const CONTEXT_PLAN: &str = "studio/context/context_plan.py";
const CONTEXT: &str = "studio/context";
/// `Kit.Lifts.LOWER`: the lower floor's key, its storey.
const LOWER: [&str; 2] = ["Lifts", "LOWER"];
/// `Kit.Lifts.TowerFloors.LegTerrace1` to `LegTerrace6`'s storeys (G5, 2e9261533, not on this stack's Kit).
const LEG_STOREYS: [u32; 6] = [139, 147, 155, 163, 171, 179];
/// The lift rows' path root.
const PATH_ROOT: &str = "Workspace.DalbitSeoul.Towers";
/// The hall's element block and the heads' face (`towers.<tower>.lobby.1.4.0`).
const HALL: u32 = 1;
const HEADS: u32 = 4;

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The storey rule from its homes.
fn storey() -> StoreyRule {
    let py = PySource::load(&repo(), CONTEXT_PLAN).unwrap();
    let kit = Kit::load(&repo()).unwrap();
    StoreyRule {
        m_per_stud: py.number("M_PER_STUD", &[]).unwrap(),
        lower_storey: kit.str(&LOWER).unwrap().parse().unwrap(),
        altitude_m: py.number("ALTITUDE_M", &[]).unwrap(),
    }
}

/// The places kept from today's towers, read once.
fn places() -> &'static BTreeMap<TowerKey, Places> {
    static PLACES: OnceLock<BTreeMap<TowerKey, Places>> = OnceLock::new();
    PLACES.get_or_init(|| places::read(&repo().join(CONTEXT)).unwrap())
}

/// A tower as the port builds it: its pieces, its collar's bay and its placement on its site.
struct Built {
    t: Tower,
    bay: StadiumBay,
    place: Placement,
}

/// The tower built from its fixture's seed and placed on its site.
fn built(tower: TowerKey) -> Built {
    let study = StudyTower::of_tower_key(tower);
    let fx = read_json(&tower_fixture(study.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    let data = SiteData::load().unwrap();
    let bay = match study {
        StudyTower::Gust => build_gust(&mut t, &mut rng, &data).unwrap(),
        StudyTower::Needle => build_needle(&mut t, &mut rng, &data).unwrap().0,
        StudyTower::Gate => build_gate(&mut t, &mut rng, &data).unwrap(),
    };
    let site = &data.sites[study.as_str()];
    let place = Placement {
        tower,
        centre: site.c,
        yaw_deg: site.yaw,
    };
    Built { t, bay, place }
}

/// The built towers and their ground levels, made once.
fn towers() -> &'static BTreeMap<TowerKey, (Built, Ground)> {
    static ALL: OnceLock<BTreeMap<TowerKey, (Built, Ground)>> = OnceLock::new();
    ALL.get_or_init(|| {
        let rule = storey();
        let lobby = game_park_support::values().lobby;
        TowerKey::ALL
            .into_iter()
            .map(|tower| {
                let b = built(tower);
                let inputs = Inputs {
                    places: &places()[&tower],
                    lobby: &lobby,
                    storey: &rule,
                };
                let g = layout(&b.t, &b.bay, &b.place, &inputs).unwrap();
                (tower, (b, g))
            })
            .collect()
    })
}

/// The tower's ground level.
fn ground(tower: TowerKey) -> &'static Ground {
    &towers()[&tower].1
}

/// A plan polygon's area.
fn area(p: &[Vec2]) -> f64 {
    (0..p.len())
        .map(|i| p[i].cross(p[(i + 1) % p.len()]))
        .sum::<f64>()
        .abs()
        / 2.0
}

#[test]
fn the_places_are_read_from_the_towers_pages() {
    for tower in TowerKey::ALL {
        let p = &places()[&tower];
        assert!(area(&p.stair) > 0.0 && area(&p.shaft) > 0.0, "{tower:?}");
        assert!((p.arrival[1] - p.arrival[0]).length() > 0.0 && (p.door[1] - p.door[0]).length() > 0.0);
        assert!(p.wall_t > 0.0, "{tower:?}");
    }
}

#[test]
fn every_lift_path_resolves_to_a_lift_lobby_model() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        assert!(!g.lifts.is_empty(), "{tower:?}");
        for row in &g.lifts {
            let found = g.models.iter().any(|(id, path)| {
                path.last() == Some(&M_LIFT)
                    && row.path == format!("{PATH_ROOT}.{}.{}", tower.key(), path.join("."))
                    && g.out.rows.get(id).is_some_and(|r| !r.is_empty())
            });
            assert!(found, "{tower:?} {}: no LiftLobby model at {}", row.floor, row.path);
        }
    }
}

#[test]
fn the_banks_meet_the_lift_row_contract() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let mut walls: Vec<Option<&str>> = g.lifts.iter().map(|r| r.wall).collect();
        walls.dedup();
        for wall in walls {
            let bank: Vec<_> = g.lifts.iter().filter(|r| r.wall == wall).collect();
            let a = bank[0];
            for r in &bank {
                let (st, a) = (&r.stop, &a.stop);
                assert!(
                    st.on_plan_x_wall(),
                    "{tower:?} {}: the lift wall runs across plan x",
                    r.floor
                );
                for (x, y) in [
                    (st.face.x, a.face.x),
                    (st.inward.x, a.inward.x),
                    (st.door1.y, a.door1.y),
                    (st.call_panel.y, a.call_panel.y),
                    (st.directory.y, a.directory.y),
                ] {
                    assert!(
                        (x - y).abs() < 1e-9,
                        "{tower:?} {wall:?}: {} stands on another wall",
                        r.floor
                    );
                }
                assert_eq!(r.storey.is_none(), r.floor == "Lobby", "{tower:?} {}", r.floor);
            }
        }
    }
    let gate = ground(TowerKey::SkyGate);
    let legs: Vec<_> = gate
        .lifts
        .iter()
        .filter(|r| r.floor.starts_with("LegTerrace"))
        .collect();
    assert_eq!(legs.len(), LEG_STOREYS.len());
    for (k, r) in legs.iter().enumerate() {
        assert_eq!(r.floor, format!("LegTerrace{}", k + 1));
        assert_eq!(r.storey, Some(LEG_STOREYS[k]), "{}: Kit's storey", r.floor);
        assert_eq!(r.wall, Some(if k % 2 == 0 { "LegA" } else { "LegB" }));
    }
    assert!(
        gate.models
            .keys()
            .all(|id| !(id.kind() == Some(ElementKind::Lobby) && id_b(id) == Some(0))),
        "lobby.0 is L5's park lobby"
    );
}

/// An element's block index.
fn id_b(id: &ElementId) -> Option<u32> {
    match id.part {
        seoul_facades::names::ElementPart::Element { b, .. } => Some(b),
        _ => None,
    }
}

#[test]
fn every_stop_reserves_its_volume() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        for row in g.lifts.iter().filter(|r| r.floor != "Lobby") {
            let v = g.stops.iter().find(|s| s.floor == row.floor);
            let v = v.unwrap_or_else(|| panic!("{tower:?} {}: no reserved volume", row.floor));
            let tp = row.stop.teleport;
            assert!(
                v.holds(tp),
                "{tower:?} {}: the lift's teleport is outside its stop",
                row.floor
            );
        }
    }
}

/// The street lobby's primary walk is a polyline: one leg from the street through each of its lobby package's waypoints
/// to the stand before the lift hall's mouth (one straight leg with none), where the walk to the lift starts.
#[test]
fn the_primary_walk_runs_through_its_waypoints_to_the_lift_halls_stand() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let legs: Vec<&Walk> = g.walks.iter().filter(|w| w.name == WALK_CORE).collect();
        assert_eq!(legs.len(), hall_via(tower).len() + 1, "{tower:?}");
        for pair in legs.windows(2) {
            assert_eq!(pair[0].to, pair[1].from, "{tower:?}: the legs chain");
        }
        let stand = legs.last().unwrap().to;
        assert!(
            g.walks.iter().any(|w| w.name != WALK_CORE && w.from == stand),
            "{tower:?}: the lift's walk starts at the stand"
        );
    }
}

#[test]
fn every_walk_is_continuous_and_every_reachable_drop_is_guarded() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        assert!(!g.walks.is_empty());
        // One flood per start and width.
        let mut done = vec![false; g.walks.len()];
        for i in 0..g.walks.len() {
            if done[i] {
                continue;
            }
            let (from, width) = (g.walks[i].from, g.walks[i].width);
            let set: Vec<usize> = (i..g.walks.len())
                .filter(|&k| g.walks[k].from == from && g.walks[k].width == width)
                .collect();
            let ends: Vec<_> = set.iter().map(|&k| g.walks[k].to).collect();
            let r = walks(g, from, width, &ends);
            for (n, &k) in set.iter().enumerate() {
                let w = &g.walks[k];
                assert!(
                    r.reached[n],
                    "{tower:?}: {} from {:?} to {:?} not reached ({} points)",
                    w.name, w.from, w.to, r.visited
                );
                done[k] = true;
            }
            assert!(
                r.unguarded.is_empty(),
                "{tower:?}: from {from:?}: unguarded edges, the first at {:?} ({} in all)",
                r.unguarded[0],
                r.unguarded.len()
            );
        }
    }
}

/// Nothing the ground level builds enters a study solid: the below-street heads stop at the junction-bay glass, and the
/// thresholds at the study's floors, frames and glass, a leg terrace's glass cut at its stop's portal
/// (`lower::opening`) so the glass under the doorway holds that strip of the floor (the director's rulings D and
/// 6(a)).
#[test]
fn nothing_enters_a_study_solid() {
    for tower in TowerKey::ALL {
        let (_, g) = &towers()[&tower];
        let hits: Vec<_> = g
            .changes
            .iter()
            .filter(|c| matches!(c, StudyChange::Intrusion { .. }))
            .collect();
        assert!(hits.is_empty(), "{tower:?}: {} intrusions: {hits:?}", hits.len());
    }
}

/// The glass rows the lowering writes across the doorways of one kind of leg stop: for each walk named `name`, the
/// opening at its level (its span on the face and its head) swept square to the face from the walk's start to its end,
/// sampled every [`WALK_STEP`] through the face, every [`UP_STEP`] up and at [`ACROSS`] places across the span; each
/// glass row holding a sample, by the stop's level.
fn glass_across(b: &Built, g: &Ground, name: &str) -> Vec<(f64, PieceTag)> {
    let glass: Vec<PieceTag> =
        b.t.prims
            .iter()
            .filter_map(|p| match p {
                Prim::Prism {
                    glass: Some(_), tag, ..
                } => Some(*tag),
                _ => None,
            })
            .collect();
    let lowered = lower_sampled(
        &b.t,
        &b.t.prims,
        &b.place,
        &|mat: Mat| finish(mat, b.place.tower),
        &|_: &PieceTag| ElementId::container(b.place.tower),
        &[],
        Coplanar::read(&Kit::load(&repo()).unwrap()).unwrap().0,
        None,
        &g.doors,
    )
    .unwrap();
    let rows: Vec<(Frame, Vec3, PieceTag)> = lowered
        .rows
        .values()
        .flatten()
        .filter(|r| glass.contains(&r.tag))
        .map(|r| {
            let [yaw, pitch, roll] = r.angles;
            (
                Frame::from_row(r.centre, RowAngles { yaw, pitch, roll }),
                r.size * HALF_OF,
                r.tag,
            )
        })
        .collect();
    let mut hits = Vec::new();
    for w in g.walks.iter().filter(|w| w.name == name) {
        let (at, head) = g
            .changes
            .iter()
            .find_map(|c| match c {
                StudyChange::Opening { at, z, .. } if (z[0] - w.from.z).abs() <= WALK_STEP => Some((*at, z[1])),
                _ => None,
            })
            .unwrap_or_else(|| panic!("no opening at the walk's level {}", w.from.z));
        let along = (at[1] - at[0]) * (1.0 / (at[1] - at[0]).length());
        let n = Vec2::new(-along.y, along.x);
        let depth = |p: Vec3| (p.plan() - at[0]).dot(n);
        let (d0, d1) = (depth(w.from).min(depth(w.to)), depth(w.from).max(depth(w.to)));
        let near: Vec<&(Frame, Vec3, PieceTag)> = rows
            .iter()
            .filter(|(f, h, _)| {
                let c = f.point_to_world(Vec3::ZERO);
                (c.plan() - (at[0] + at[1]) * HALF_OF).length() <= h.length() + (at[1] - at[0]).length() + d1 - d0
            })
            .collect();
        for i in 1..ACROSS {
            let on = at[0].lerp(at[1], i as f64 / ACROSS as f64);
            let steps = ((d1 - d0) / WALK_STEP).ceil() as usize;
            for k in 0..=steps {
                let plan = on + n * (d0 + k as f64 * WALK_STEP);
                let mut z = w.from.z + UP_STEP;
                while z < head {
                    let p = Vec3::new(plan.x, plan.y, z);
                    for (f, h, tag) in &near {
                        let q = f.point_to_local(p);
                        if q.x.abs() < h.x && q.y.abs() < h.y && q.z.abs() < h.z {
                            hits.push((w.from.z, *tag));
                        }
                    }
                    z += UP_STEP;
                }
            }
        }
    }
    hits.sort_by(|a, c| a.0.total_cmp(&c.0).then(a.1.cmp(&c.1)));
    hits.dedup();
    hits
}

/// The places across a doorway's span the sweep samples, less one (the span's ends left out).
const ACROSS: usize = 8;
/// The sweep's step up a doorway, studs.
const UP_STEP: f64 = 1.0;
/// The sweep's step through a doorway, studs: under the glass panels' depth, so a panel across it holds a sample.
const WALK_STEP: f64 = 0.1;
/// Halves a size.
const HALF_OF: f64 = 0.5;

/// SKY GATE's eight leg-stop doorways are open: no glass row the lowering writes stands across a stop's walk between
/// its floor and its opening's head (the face's glass is cut at a terrace stop's portal and at a park stop's door,
/// `lower::opening`).
#[test]
fn the_leg_stop_doorways_are_open() {
    let (b, g) = &towers()[&TowerKey::SkyGate];
    let parks = 2;
    assert_eq!(g.doors.len(), parks, "the park stops' doors");
    for (name, stops) in [(WALK_LEG, 6), (WALK_PARK, parks)] {
        assert_eq!(g.walks.iter().filter(|w| w.name == name).count(), stops, "{name}");
        let shut = glass_across(b, g, name);
        assert!(shut.is_empty(), "glass across {name}: {shut:?}");
    }
}

#[test]
fn a_study_solid_in_the_hall_is_found() {
    let tower = TowerKey::Needle;
    let (b, g) = &towers()[&tower];
    let before = check::intrusions(
        &g.out,
        &b.t,
        &b.place,
        &[],
        &g.doors,
        game_park_support::values().lobby.set,
    )
    .unwrap()
    .len();
    let mut t = b.t.clone();
    // A study box in the hall over the lift teleport, on its floor.
    let tp = g.lifts[0].stop.teleport;
    let at = b.place;
    let (s, c) = at.yaw_deg.to_radians().sin_cos();
    let (dx, dy) = (tp.x - at.centre[0], tp.y - at.centre[1]);
    // The study point whose plan is (tp.x, tp.y): the placement's turn undone.
    let (x, z) = (dx * c + dy * s, dx * s - dy * c);
    let m = [
        10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 0.0, x, 5.0, z, 1.0,
    ];
    let tag = PieceTag {
        builder: seoul_facades::names::Builder::Needle,
        helper: seoul_facades::names::Helper::Inline,
        site: 0,
        call: 0,
    };
    t.boxes.entry(Mat::Stone).push(Tagged { piece: m, tag });
    let after = check::intrusions(
        &g.out,
        &t,
        &b.place,
        &[],
        &g.doors,
        game_park_support::values().lobby.set,
    )
    .unwrap()
    .len();
    assert!(after > before, "{after} intrusions with the box, {before} without");
}

#[test]
fn the_plinth_band_is_the_collar_outside_the_glass() {
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let plinth: Vec<&Prim> = b.t.prims.iter().filter(|p| is_plinth(p)).collect();
        assert!(!plinth.is_empty(), "{tower:?}: no plinth prism");
        let drawn: f64 = plinth
            .iter()
            .map(|p| match p {
                Prim::Prism { pb, .. } => area(&pb.iter().map(|q| Vec2::new(q[0], q[1])).collect::<Vec<_>>()),
                _ => 0.0,
            })
            .sum();
        let (band, study) = g
            .changes
            .iter()
            .find_map(|c| match c {
                StudyChange::PlinthBand {
                    band_area, study_area, ..
                } => Some((*band_area, *study_area)),
                _ => None,
            })
            .unwrap();
        assert!(
            (drawn - study).abs() < 1e-6 * study,
            "{tower:?}: the plinth prisms {drawn} against the band's study area {study}"
        );
        let block0 = area(&b.bay.o.pts.iter().map(|q| Vec2::new(q[0], q[1])).collect::<Vec<_>>());
        assert!(
            band < study && study < block0,
            "{tower:?}: band {band}, study {study}, collar outline {block0}"
        );
    }
}

#[test]
fn the_junction_prism_is_gusts_one_warm_storey() {
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let glows = b.t.prims.iter().filter(|p| is_junction_glow(p)).count();
        assert_eq!(glows, usize::from(tower == TowerKey::Gust), "{tower:?}");
        let hollow = g
            .changes
            .iter()
            .filter(|c| matches!(c, StudyChange::Hollow { .. }))
            .count();
        assert_eq!(hollow, glows, "{tower:?}: the hollow prism is recorded");
    }
}

/// No two of a tower's ground rows of differing looks share a face plane (`towers.coplanar` over them): the leg stops'
/// floors reach a set under the lift lobby's feet and their sills end a set under the floor's top, and the heads' guard
/// glass stands a set in from its rail's face, stops a set short of its rail's ends and stands a set over the floor (brief 64 item 28, the director's ruling 4). Catches a ground placement rule that puts
/// a face in another finish's plane.
#[test]
fn no_ground_rows_share_a_face_plane_across_looks() {
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(&kit).unwrap().coplanar_tol;
    let set = game_park_support::values().lobby.set;
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let owned: Vec<(ElementId, Vec<PartRow>)> = g
            .out
            .rows
            .iter()
            .map(|(id, rows)| (*id, rows.iter().map(|r| r.part.clone()).collect()))
            .collect();
        let rows: Vec<(ElementId, &[PartRow])> = owned.iter().map(|(id, r)| (*id, r.as_slice())).collect();
        let out = coplanar(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH).unwrap();
        let failed: Vec<_> = out.iter().filter(|o| !o.passed).collect();
        assert!(failed.is_empty(), "{tower:?}: {failed:?}");
        let heads = ElementId::new(tower, ElementKind::Lobby, HALL, HEADS, 0);
        let glass = finish(Mat::Bglass, tower);
        for r in g
            .out
            .rows
            .get(&heads)
            .into_iter()
            .flatten()
            .filter(|r| r.part.finish == glass)
        {
            // A glass the junction-bay glass cuts is a slab, its frame not the box's, so its foot is its solid's lowest.
            let foot = row_solid(&r.part)
                .unwrap()
                .polyhedron()
                .unwrap()
                .aabb()
                .unwrap()
                .min()
                .z;
            assert!(
                (foot - set).abs() < 1e-9,
                "{tower:?}: a heads guard glass's foot at {foot}"
            );
        }
    }
}

#[test]
#[ignore = "builds the three towers' ground levels: run by hand for the counts"]
fn count_the_ground_rows() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let rows: usize = g.out.rows.values().map(Vec::len).sum();
        let intrusions: Vec<_> = g
            .changes
            .iter()
            .filter(|c| matches!(c, StudyChange::Intrusion { .. }))
            .collect();
        println!(
            "{tower:?}: {rows} ground rows in {} elements, {} lights, {} lift rows, {} stops, {} intrusions: \
             {intrusions:?}",
            g.out.rows.len(),
            g.out.lights.values().map(Vec::len).sum::<usize>(),
            g.lifts.len(),
            g.stops.len(),
            intrusions.len()
        );
    }
}
