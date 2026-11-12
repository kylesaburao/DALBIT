//! G3's tests: the towers' ground level and stops (brief 64 package G3; the plan's section 8), on the three towers as
//! the port builds them (each from its fixture's `seedStart`, placed on its site), with the places kept from today's
//! towers read from the committed Towers pages, and the lift lobby's values and the storey rule's from their homes. Run with
//! `cargo test -p seoul-facades --test game_ground`; the walk test is slow unoptimised (a test opt-level shortens it).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod support;

use seoul_facades::run::band::page_portal;
use seoul_facades::run::fit::seat_fit;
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
/// The hall's lift lobby's face (`towers.<tower>.lobby.1.2.0`).
const HALL_LIFT: u32 = 2;
/// The shaft enclosure's parts' name (`seoul_towers_layout.py`'s `N_SHAFT`), its pit's among them.
const SHAFT: &str = seoul_facades::game::park::lobby::names::name::SHAFT;

/// Whether a lobby row is its shafts' pit: a shaft part whose top is the parked car's floor's underside at the street
/// (the floor's foot, a car slab under it).
fn is_pit(r: &seoul_facades::game::GameRow) -> bool {
    let v = game_park_support::values().lobby;
    r.name == Some(SHAFT) && (r.part.centre.z + r.part.size.z / 2.0 + v.car_slab).abs() < NEAR
}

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
    PLACES.get_or_init(|| places::read_run(&repo(), &repo().join(CONTEXT)).unwrap())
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
    // The run's stage 1: the junction seat fitted to the rig's real column tops (`run::fit`).
    let mut data = SiteData::load().unwrap();
    let portal = page_portal(&repo().join(CONTEXT)).unwrap();
    data.seat_fit = seat_fit(&portal, &data).unwrap().0;
    data.seat_fit.heads = seoul_facades::run::fit::heads(places());
    let cx = seoul_towers::context::TowerContext::load(&repo()).unwrap();
    let forms = seoul_facades::run::place::forms(&cx).unwrap();
    let joints = seoul_facades::run::fit::joints(&cx, &forms).unwrap();
    (data.seat_fit.openings, data.seat_fit.drum) = seoul_facades::run::fit::drum(&cx, &joints);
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

/// The towers' ground levels placed as the run places them (`run::place`: each on its slid pad, its yaw the pad's
/// bearing, off the output lattice where the lobbies' turns are on it), made once.
fn run_grounds() -> &'static BTreeMap<TowerKey, Ground> {
    static ALL: OnceLock<BTreeMap<TowerKey, Ground>> = OnceLock::new();
    ALL.get_or_init(|| {
        let rule = storey();
        let lobby = game_park_support::values().lobby;
        let cx = seoul_towers::context::TowerContext::load(&repo()).unwrap();
        let forms = seoul_facades::run::place::forms(&cx).unwrap();
        TowerKey::ALL
            .into_iter()
            .map(|tower| {
                let b = built(tower);
                let place = seoul_facades::run::place::placement(tower, &forms[&tower].form);
                let inputs = Inputs {
                    places: &places()[&tower],
                    lobby: &lobby,
                    storey: &rule,
                };
                (tower, layout(&b.t, &b.bay, &place, &inputs).unwrap())
            })
            .collect()
    })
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
                assert_eq!(
                    st.turn, a.turn,
                    "{tower:?} {wall:?}: {} has another turn or pivot",
                    r.floor
                );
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
            let tp = row.stop.world(row.stop.teleport);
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
    // On the site and as the run places it (off the lattice the lobbies' turns are on): no seam of the floor shows.
    let placed = TowerKey::ALL
        .into_iter()
        .flat_map(|tower| [(tower, ground(tower)), (tower, &run_grounds()[&tower])]);
    for (tower, g) in placed {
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
    let seat = b.t.collar_seat.as_ref().map_or(0, |s| s.doors.len());
    // The park stops' doors, the street entrance's and the junction seat's tower doors.
    assert_eq!(
        g.doors.len(),
        parks + 1 + seat,
        "the park stops' doors, the street entrance's and the tower doors"
    );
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
    let tp = g.lifts[0].stop.world(g.lifts[0].stop.teleport);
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
/// glass stands a set in from its rail's face, stops a set short of its rail's ends and stands a set over the floor (brief 64 item 28, the director's ruling 4); the street lobby's feet start a set
/// over its floor's foot and its sills end a set under its top, so the floor, laid on the tower's yaw, never shares a
/// plane with the lobby, turned by its lattice turn. Each tower placed as the fixtures and as the run place it (the
/// run's yaw is off the lattice). Catches a ground placement rule that puts a face in another finish's plane.
#[test]
fn no_ground_rows_share_a_face_plane_across_looks() {
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(&kit).unwrap().coplanar_tol;
    let set = game_park_support::values().lobby.set;
    let placed = TowerKey::ALL
        .into_iter()
        .flat_map(|tower| [(tower, ground(tower)), (tower, &run_grounds()[&tower])]);
    for (tower, g) in placed {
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

/// Today's lift rows (every tower's stops, their fields in plan axes, as the lobbies stood before item 30.3 turned them)
/// and NEEDLE's `LiftLobby` rows, dumped from main before the turn.
const TODAY: &str = "lift_stops_today.json";
/// The output lattice's half step: a pivot snapped to it moves a lobby's local fields no further.
const HALF_STEP: f64 = 5e-4;
/// Angles and unit lengths computed two ways agree this closely.
const NEAR: f64 = 1e-6;
/// A quarter turn, degrees.
const QUARTER: f64 = 90.0;
/// The street hall's ceiling: the collar's slab's foot (the plan's section 8: the hall from 0 to 88).
const HALL_CEILING: f64 = 88.0;
/// The models a core bank stop's shell is in: the street lobby's core, a sky stop's floor.
const CORE_MODEL: [&str; 2] = ["Lobby", "Core"];
const SKY_MODEL: [&str; 1] = ["SkyFloor"];

/// Today's dump, read once.
fn today() -> &'static serde_json::Value {
    static TODAY_JSON: OnceLock<serde_json::Value> = OnceLock::new();
    TODAY_JSON.get_or_init(|| read_json(&std::path::Path::new(support::FIXTURES).join(TODAY)))
}

/// A JSON point.
fn v3(v: &serde_json::Value) -> Vec3 {
    let n = |k: usize| v[k].as_f64().unwrap();
    Vec3::new(n(0), n(1), n(2))
}

/// The elements whose model path is `path`.
fn models<'a>(g: &'a Ground, path: &'a [&str]) -> impl Iterator<Item = ElementId> + 'a {
    g.models
        .iter()
        .filter(move |(_, p)| p.as_slice() == path)
        .map(|(id, _)| *id)
}

/// The elements whose model ends in `LiftLobby`.
fn lift_lobbies(g: &Ground) -> Vec<ElementId> {
    g.models
        .iter()
        .filter(|(_, p)| p.last() == Some(&M_LIFT))
        .map(|(id, _)| *id)
        .collect()
}

/// A part's local axes in plan.
fn axes(part: &PartRow) -> [Vec3; 3] {
    let [yaw, pitch, roll] = part.angles;
    Frame::from_row(part.centre, RowAngles { yaw, pitch, roll }).axes()
}

/// Whether every axis of `part` is plumb or level at a plan angle a whole number of quarter turns from `yaw`.
fn square_to(part: &PartRow, yaw: f64) -> bool {
    axes(part).iter().all(|a| {
        if (a.z.abs() - 1.0).abs() < NEAR {
            return true;
        }
        let off = (a.y.atan2(a.x).to_degrees() - yaw).rem_euclid(QUARTER);
        a.z.abs() < NEAR && (off < NEAR || QUARTER - off < NEAR)
    })
}

/// A part's plan corners.
fn plan_corners(part: &PartRow) -> Vec<Vec2> {
    let [u, v, _] = axes(part);
    let (hu, hv) = (u.plan() * (part.size.x / 2.0), v.plan() * (part.size.y / 2.0));
    let c = part.centre.plan();
    vec![c - hu - hv, c + hu - hv, c + hu + hv, c - hu + hv]
}

/// Whether `p` lies inside `part` (its box), less `inset` on every side.
fn holds(part: &PartRow, p: Vec3, inset: f64) -> bool {
    let [yaw, pitch, roll] = part.angles;
    let q = Frame::from_row(part.centre, RowAngles { yaw, pitch, roll }).point_to_local(p);
    q.x.abs() < part.size.x / 2.0 - inset
        && q.y.abs() < part.size.y / 2.0 - inset
        && q.z.abs() < part.size.z / 2.0 - inset
}

/// Whether two convex plan polygons overlap by more than `tol` across some separating axis (the axes their edges
/// give).
fn overlap(a: &[Vec2], b: &[Vec2], tol: f64) -> bool {
    for poly in [a, b] {
        for i in 0..poly.len() {
            let e = poly[(i + 1) % poly.len()] - poly[i];
            let Ok(n) = Vec2::new(-e.y, e.x).normalise() else {
                continue;
            };
            let span = |p: &[Vec2]| {
                p.iter()
                    .map(|q| q.dot(n))
                    .fold([f64::INFINITY, f64::NEG_INFINITY], |s, d| [s[0].min(d), s[1].max(d)])
            };
            let (sa, sb) = (span(a), span(b));
            if sa[1] <= sb[0] + tol || sb[1] <= sa[0] + tol {
                return false;
            }
        }
    }
    true
}

/// Every part of every `LiftLobby` and core shell stands square to its tower: each axis plumb, or level at the
/// tower's yaw (the site data's, independent of the lobbies' code) plus a whole number of quarter turns.
#[test]
fn every_lift_lobby_part_is_square_to_its_tower() {
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let yaw = b.place.yaw_deg;
        let mut ids = lift_lobbies(g);
        ids.extend(models(g, &CORE_MODEL));
        ids.extend(models(g, &SKY_MODEL));
        let mut n = 0;
        for id in ids {
            for r in &g.out.rows[&id] {
                assert!(
                    square_to(&r.part, yaw),
                    "{tower:?} {id} {:?}: angles {:?}",
                    r.name,
                    r.part.angles
                );
                n += 1;
            }
        }
        assert!(n > 0, "{tower:?}");
    }
}

/// Each lift row's local fields are today's (the lobbies keep their side and middle, only turned), but SKY GATE's core
/// bank's, which takes the park lobby's new place; a stop is turned by its tower's yaw reduced to (-45, 45], NEEDLE's
/// not at all.
#[test]
fn each_rows_local_fields_are_todays() {
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let was = today()[tower.key()]["stops"].as_array().unwrap();
        assert_eq!(was.len(), g.lifts.len(), "{tower:?}");
        for r in &g.lifts {
            let s = &r.stop;
            let off = (s.turn.deg - b.place.yaw_deg).rem_euclid(QUARTER);
            assert!(
                off < NEAR || QUARTER - off < NEAR,
                "{tower:?} {}: turn {}",
                r.floor,
                s.turn.deg
            );
            assert!(s.turn.deg > -45.0 && s.turn.deg <= 45.0, "{tower:?} {}", r.floor);
            assert_eq!(s.turn.is_turned(), tower != TowerKey::Needle, "{tower:?} {}", r.floor);
            if tower == TowerKey::SkyGate && r.wall.is_none() {
                continue;
            }
            let w = was.iter().find(|w| w["floor"] == r.floor).unwrap();
            for (key, got) in [
                ("face", s.face),
                ("inward", s.inward),
                ("along", s.along),
                ("door1", s.door1),
                ("call_panel", s.call_panel),
                ("directory", s.directory),
                ("teleport", s.teleport),
            ] {
                let d = (got - v3(&w[key])).length();
                assert!(
                    d <= HALF_STEP,
                    "{tower:?} {} {key}: {got:?} is {d} from today's",
                    r.floor
                );
            }
            for (key, got) in [
                ("z", s.z),
                ("pitch", s.pitch),
                ("depth", s.depth),
                ("bay_width", s.bay_width),
            ] {
                assert_eq!(got, w[key].as_f64().unwrap(), "{tower:?} {} {key}", r.floor);
            }
        }
    }
}

/// Today's row of the street lobby's `LiftLobby` as the hall sets it in its floor: a shaft wall reaches down its pit
/// (a car slab deeper); any other row wholly in the floor ends a set under its top, and one whose foot is the floor's
/// foot starts a set over it (the floor the lobby's car slab deep).
fn in_street_floor(name: Option<&str>, centre: &mut Vec3, size: &mut Vec3) {
    let v = game_park_support::values().lobby;
    if name == Some(SHAFT) {
        size.z += v.car_slab;
        centre.z -= v.car_slab / 2.0;
        return;
    }
    if centre.z + size.z / 2.0 <= NEAR {
        size.z -= v.set;
        centre.z -= v.set / 2.0;
    }
    if (centre.z - size.z / 2.0 + v.car_slab).abs() <= NEAR {
        size.z -= v.set;
        centre.z += v.set / 2.0;
    }
}

/// NEEDLE's yaw is a whole number of quarter turns: its lift rows and `LiftLobby` parts are today's, bit for bit, but
/// for the street lobby's rows set in the hall's floor ([`in_street_floor`]).
#[test]
fn needles_lift_rows_and_lobbies_are_todays() {
    let g = ground(TowerKey::Needle);
    let was = &today()[TowerKey::Needle.key()];
    for (r, w) in g.lifts.iter().zip(was["stops"].as_array().unwrap()) {
        assert_eq!(r.floor, w["floor"].as_str().unwrap());
        assert_eq!(r.path, w["path"].as_str().unwrap());
        for (got, key) in [
            (r.stop.face, "face"),
            (r.stop.door1, "door1"),
            (r.stop.teleport, "teleport"),
            (r.stop.call_panel, "call_panel"),
            (r.stop.directory, "directory"),
            (r.stop.inward, "inward"),
        ] {
            assert_eq!(got, v3(&w[key]), "{} {key}", r.floor);
        }
    }
    let rows: Vec<(ElementId, &seoul_facades::game::GameRow)> = lift_lobbies(g)
        .into_iter()
        .flat_map(|id| g.out.rows[&id].iter().map(move |r| (id, r)))
        .filter(|(_, r)| !is_pit(r))
        .collect();
    let was = was["rows"].as_array().unwrap();
    assert_eq!(rows.len(), was.len());
    for ((id, r), w) in rows.iter().zip(was) {
        assert_eq!(id.to_string(), w["element"].as_str().unwrap());
        assert_eq!(r.name, w["name"].as_str());
        assert_eq!(r.part.finish.to_string(), w["finish"].as_str().unwrap());
        let (mut centre, mut size) = (v3(&w["centre"]), v3(&w["size"]));
        if *id == ElementId::new(TowerKey::Needle, ElementKind::Lobby, HALL, HALL_LIFT, 0) {
            in_street_floor(w["name"].as_str(), &mut centre, &mut size);
        }
        assert_eq!(r.part.centre, centre, "{id} {:?}", r.name);
        assert_eq!(r.part.size, size, "{id} {:?}", r.name);
        let [yaw, pitch, roll] = r.part.angles;
        assert_eq!(Vec3::new(yaw, pitch, roll), v3(&w["angles"]), "{id} {:?}", r.name);
    }
}

/// A turned row's points, placed by its own turn and pivot (world = pivot + rotate(turn)(local - pivot), worked here),
/// land on the turned parts: the teleport inside the hall's zone, the call panel on the lift wall's face.
#[test]
fn a_turned_rows_points_land_on_its_parts() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        for r in g.lifts.iter().filter(|r| r.stop.turn.is_turned()) {
            let (s, c) = r.stop.turn.deg.to_radians().sin_cos();
            let p = r.stop.turn.pivot;
            let world = |q: Vec3| {
                let (x, y) = (q.x - p.x, q.y - p.y);
                Vec3::new(p.x + x * c - y * s, p.y + x * s + y * c, q.z)
            };
            let id = g
                .models
                .iter()
                .find(|(id, path)| {
                    path.last() == Some(&M_LIFT) && r.path.ends_with(&path.join(".")) && g.out.rows.contains_key(id)
                })
                .map(|(id, _)| *id)
                .unwrap();
            let rows = &g.out.rows[&id];
            let zone = rows.iter().find(|q| q.name == Some("LiftHallZone")).unwrap();
            let tp = world(r.stop.teleport) + Vec3::new(0.0, 0.0, 1.0);
            assert!(
                holds(&zone.part, tp, 0.0),
                "{tower:?} {}: the teleport outside the zone",
                r.floor
            );
            // Just in front of the wall's face, at the panel's height: in the zone; just behind it: in a wall row.
            let inward = world(r.stop.face + r.stop.inward) - world(r.stop.face);
            let panel = world(r.stop.call_panel) + Vec3::new(0.0, 0.0, 1.0);
            assert!(holds(&zone.part, panel + inward * 0.1, 0.0), "{tower:?} {}", r.floor);
            assert!(
                rows.iter()
                    .any(|q| q.name == Some("LobbyWall") && holds(&q.part, panel - inward * 0.1, 0.0)),
                "{tower:?} {}: no lift wall behind the call panel",
                r.floor
            );
        }
    }
}

/// Each core bank stop stands in its core shell, turned with it: the street lobby's (`Lobby.Core`) from the hall's
/// floor to its ceiling, GUST's and NEEDLE's sky stops' (in `SkyFloor`) from the floor to the storey's head; the shell's
/// plan outline holds the lobby, and the hall's mouth is open.
#[test]
fn each_core_bank_stop_stands_in_its_shell() {
    let v = game_park_support::values().lobby;
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let mut stops = vec![("Lobby", &CORE_MODEL[..], [0.0, HALL_CEILING])];
        if tower != TowerKey::SkyGate {
            let head = g.stops.iter().find(|s| s.floor == "SkyFloor").unwrap().z;
            stops.push(("SkyFloor", &SKY_MODEL[..], head));
        }
        for (floor, model, z) in stops {
            let shell: Vec<ElementId> = models(g, model).collect();
            assert_eq!(shell.len(), 1, "{tower:?} {floor}: one shell");
            let rows = &g.out.rows[&shell[0]];
            assert!(!rows.is_empty(), "{tower:?} {floor}");
            let low = rows
                .iter()
                .map(|r| r.part.centre.z - r.part.size.z / 2.0)
                .fold(f64::INFINITY, f64::min);
            let high = rows
                .iter()
                .map(|r| r.part.centre.z + r.part.size.z / 2.0)
                .fold(f64::NEG_INFINITY, f64::max);
            assert!(
                (low - z[0]).abs() < NEAR && (high - z[1]).abs() < NEAR,
                "{tower:?} {floor}: {low} to {high}"
            );
            let outline = crate_hull(rows.iter().flat_map(|r| plan_corners(&r.part)).collect());
            let row = g.lifts.iter().find(|r| r.floor == floor).unwrap();
            let lobby = g
                .models
                .iter()
                .find(|(_, p)| p.last() == Some(&M_LIFT) && row.path.ends_with(&p.join(".")))
                .map(|(id, _)| *id)
                .unwrap();
            for r in &g.out.rows[&lobby] {
                for q in plan_corners(&r.part) {
                    assert!(
                        inside_hull(&outline, q),
                        "{tower:?} {floor}: {:?} outside its shell",
                        r.name
                    );
                }
            }
            let s = &row.stop;
            // The mouth's middle (the face's point is the hall's middle across), a stud over the floor.
            let mouth = s.world(s.face + s.inward * (v.front_clear + v.core_wall)) + Vec3::new(0.0, 0.0, 1.0);
            let out = s.world(s.face + s.inward * 2.0) - s.world(s.face + s.inward);
            for p in [mouth - out * 0.1, mouth + out * 0.1] {
                assert!(
                    rows.iter().all(|r| !holds(&r.part, p, 0.0)),
                    "{tower:?} {floor}: the mouth is shut"
                );
            }
        }
    }
}

/// The street lobby and its core keep clear of the heads Below lands (`places`): no part of them overlaps the stair's
/// opening or the service lift's shaft in plan.
#[test]
fn the_street_lobby_and_its_core_keep_clear_of_belows_heads() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let h = &places()[&tower];
        let mut ids: Vec<ElementId> = models(g, &CORE_MODEL).collect();
        ids.extend(models(g, &["Lobby", M_LIFT]));
        for id in ids {
            for r in &g.out.rows[&id] {
                let foot = plan_corners(&r.part);
                for (what, poly) in [("stair", &h.stair), ("shaft", &h.shaft)] {
                    assert!(
                        !overlap(&foot, &crate_hull(poly.clone()), NEAR),
                        "{tower:?} {id} {:?} over the {what}",
                        r.name
                    );
                }
            }
        }
    }
}

/// The convex hull of plan points, counter-clockwise.
fn crate_hull(points: Vec<Vec2>) -> Vec<Vec2> {
    let mut p = points;
    p.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    p.dedup_by(|a, b| (*a - *b).length() < NEAR);
    if p.len() < 3 {
        return p;
    }
    let mut hull: Vec<Vec2> = Vec::new();
    for pass in 0..2 {
        let start = hull.len();
        let iter: Box<dyn Iterator<Item = &Vec2>> = if pass == 0 {
            Box::new(p.iter())
        } else {
            Box::new(p.iter().rev())
        };
        for &q in iter {
            while hull.len() >= start + 2
                && (hull[hull.len() - 1] - hull[hull.len() - 2]).cross(q - hull[hull.len() - 2]) <= 0.0
            {
                hull.pop();
            }
            hull.push(q);
        }
        hull.pop();
    }
    hull
}

/// Whether `q` lies in the counter-clockwise convex `hull` (within [`NEAR`]).
fn inside_hull(hull: &[Vec2], q: Vec2) -> bool {
    (0..hull.len()).all(|i| {
        let (a, b) = (hull[i], hull[(i + 1) % hull.len()]);
        (b - a).cross(q - a) >= -NEAR * (b - a).length()
    })
}

/// The run refuses a bank in two frames (`run::lifts::check_banks`): every tower's rows pass, and a copy with one row's
/// turn changed, or one row's pivot, fails.
#[test]
fn a_bank_in_two_frames_is_refused() {
    use seoul_facades::run::lifts::{LiftFact, LiftHeights, StopNames, check_banks};
    let heights = LiftHeights {
        call_panel: 0.0,
        directory: 0.0,
    };
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let facts: Vec<LiftFact> = g
            .lifts
            .iter()
            .map(|r| {
                let names = StopNames {
                    floor: r.floor,
                    wall: r.wall,
                    storey: r.storey,
                    path: &r.path,
                };
                LiftFact::of(names, &r.stop, &heights).unwrap()
            })
            .collect();
        check_banks(&facts).unwrap();
        let mut turned = facts.clone();
        let last = turned.len() - 1;
        turned[last].turn = Some(turned[last].turn.unwrap_or(0.0) + 1.0);
        assert!(check_banks(&turned).is_err(), "{tower:?}: a turn apart");
        if tower != TowerKey::Needle {
            let mut moved = facts.clone();
            moved[last].pivot = moved[last].pivot.map(|[x, y]| [x + 1.0, y]);
            assert!(check_banks(&moved).is_err(), "{tower:?}: a pivot apart");
        }
    }
}

/// The street entrance's opening in the hall's glass: its span's ends on the glass's line and its foot and head (the one
/// opening the ground level records from the street).
fn entrance_opening(g: &Ground) -> ([Vec2; 2], [f64; 2]) {
    let found: Vec<_> = g
        .changes
        .iter()
        .filter_map(|c| match c {
            StudyChange::Opening { at, z, .. } if z[0] == 0.0 => Some((*at, *z)),
            _ => None,
        })
        .collect();
    assert_eq!(found.len(), 1);
    found[0]
}

/// Each tower's street portal is open through the hall's glass, and only there: the lowering cuts the collar's glass
/// quad round the entrance's cut ([`Door`] from the ground level, `lower::opening`), so no lowered row holds a point of
/// the cut's span from the street to its head through the glass's depth; a set (`Kit.Detail.COPLANAR_SET`) past each
/// of its sides and its head the glass stands again, and only one study quad loses any glass.
#[test]
fn each_street_portal_is_open_through_the_halls_glass() {
    use seoul_facades::lower::limits::PANEL_DEPTH;
    let set = game_park_support::values().lobby.set;
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let lower = |doors: &[seoul_facades::lower::opening::Door]| {
            lower_sampled(
                &b.t,
                &b.t.prims,
                &b.place,
                &|mat: Mat| finish(mat, b.place.tower),
                &|_: &PieceTag| ElementId::container(b.place.tower),
                &[],
                Coplanar::read(&Kit::load(&repo()).unwrap()).unwrap().0,
                None,
                doors,
            )
            .unwrap()
        };
        let rows: Vec<PartRow> = lower(&g.doors).rows.into_values().flatten().collect();
        let quads: Vec<PieceTag> =
            b.t.prims
                .iter()
                .filter_map(|p| match p {
                    Prim::Quad {
                        mat: Mat::Glass0 | Mat::Glass1 | Mat::Glass2,
                        tag,
                        ..
                    } => Some(*tag),
                    _ => None,
                })
                .collect();
        let glass: Vec<&PartRow> = rows.iter().filter(|r| quads.contains(&r.tag)).collect();
        let ([a, c], [z0, z1]) = entrance_opening(g);
        let along = (c - a) * (1.0 / (c - a).length());
        let (lo, hi) = (a.dot(along).min(c.dot(along)), a.dot(along).max(c.dot(along)));
        let n = Vec2::new(-along.y, along.x);
        let face = a.dot(n);
        let at = |u: f64, d: f64, z: f64| {
            let p = along * u + n * (face + d);
            Vec3::new(p.x, p.y, z)
        };
        let held = |p: Vec3| glass.iter().any(|r| holds(r, p, 0.0));
        let blocked = |p: Vec3| rows.iter().any(|r| holds(r, p, 0.0));
        let depth = PANEL_DEPTH + 1.0;
        for i in 1..ACROSS {
            let u = lo + (hi - lo) * i as f64 / ACROSS as f64;
            let mut d = -depth;
            while d <= depth {
                let mut z = z0 + UP_STEP / 2.0;
                while z < z1 {
                    assert!(
                        !blocked(at(u, d, z)),
                        "{tower:?}: glass across the street portal at {:?}",
                        at(u, d, z)
                    );
                    z += UP_STEP;
                }
                d += WALK_STEP;
            }
        }
        // Inside the panel's depth: the glass stands again a set past each side and the head, not half a set past.
        let mid = (z0 + z1) / 2.0;
        let behind = |d: f64| {
            [d, -d]
                .into_iter()
                .find(|&x| [lo - 2.0 * set, hi + 2.0 * set].iter().all(|&u| held(at(u, x, mid))))
        };
        let d = behind(PANEL_DEPTH / 2.0).unwrap_or_else(|| panic!("{tower:?}: no glass beside the portal"));
        assert!(
            held(at((lo + hi) / 2.0, d, z1 + 2.0 * set)),
            "{tower:?}: no glass over the portal"
        );
        for p in [
            at(lo - set / 2.0, d, mid),
            at(hi + set / 2.0, d, mid),
            at((lo + hi) / 2.0, d, z1 + set / 2.0),
        ] {
            assert!(
                !held(p),
                "{tower:?}: the glass at {p:?} isn't a set back from the portal"
            );
        }
        // Only the entrance's quad changed: without its door, every other row is the same.
        let entrance: Vec<_> = g
            .doors
            .iter()
            .filter(|door| (door.centre.z - mid).abs() < NEAR)
            .copied()
            .collect();
        assert_eq!(entrance.len(), 1, "{tower:?}: one street door");
        let others: Vec<_> = g.doors.iter().filter(|door| **door != entrance[0]).copied().collect();
        let without: Vec<PartRow> = lower(&others).rows.into_values().flatten().collect();
        let changed: std::collections::BTreeSet<PieceTag> = without
            .iter()
            .filter(|r| !rows.contains(r))
            .chain(rows.iter().filter(|r| !without.contains(r)))
            .map(|r| r.tag)
            .collect();
        assert_eq!(changed.len(), 1, "{tower:?}: {changed:?}");
        assert!(quads.contains(changed.iter().next().unwrap()), "{tower:?}");
    }
}

/// Each tower's grade footprint: its outer bound (the facts' `footprint`, `run::footprint`) holds every piece Site
/// cuts to (`run::grade_parts`, the facts' `gradeParts`), and the pieces hold the plinth's outline (block 0's offset 25)
/// on the main faces and, on NEEDLE, its main fins' strips (html lines 967 to 973) where they reach the street proud of
/// the fins' prisms; the bound bridges hollows the pieces don't fill.
#[test]
fn the_grade_footprint_holds_the_plinth_and_needles_fin_strips() {
    use seoul_facades::study::needle::sites::FIN;
    for tower in TowerKey::ALL {
        let b = &towers()[&tower].0;
        let poly = |pts: Vec<[f64; 2]>| -> Vec<Vec2> { pts.into_iter().map(|p| Vec2::new(p[0], p[1])).collect() };
        let fp = poly(seoul_facades::run::footprint(&b.t, &b.place).unwrap());
        let parts: Vec<Vec<Vec2>> = seoul_facades::run::grade_parts(&b.t, &b.place)
            .unwrap()
            .into_iter()
            .map(poly)
            .collect();
        // The outlines are snapped to the lattice each on its own, so a corner on another's edge may stand off it by
        // a half step from each snap: a whole step.
        let within = |hull: &[Vec2], q: Vec2| {
            (0..hull.len()).all(|i| {
                let (a, c) = (hull[i], hull[(i + 1) % hull.len()]);
                (c - a).cross(q - a) / (c - a).length() >= -2.0 * HALF_STEP
            })
        };
        let covered = |q: Vec2| parts.iter().any(|p| within(p, q));
        for p in parts.iter().flatten() {
            assert!(
                within(&fp, *p),
                "{tower:?}: a grade part's corner {p:?} outside the bound"
            );
        }
        let plan = |p: [f64; 3]| b.place.point(p).plan();
        // The collar's outline away from the drum face (its open run and the junction bay have no plinth).
        let o = &b.bay.o.pts;
        let held = o.iter().filter(|q| covered(plan([q[0], 0.0, q[1]]))).count();
        assert!(
            held + 2 >= o.len(),
            "{tower:?}: {held} of {} collar corners on the plinth",
            o.len()
        );
        if tower != TowerKey::Needle {
            continue;
        }
        let prisms = crate_hull(
            b.t.prims
                .iter()
                .filter_map(|p| match p {
                    Prim::Prism { pb, y0, .. } if *y0 == 0.0 => Some(pb.iter().map(|q| plan([q[0], 0.0, q[1]]))),
                    _ => None,
                })
                .flatten()
                .collect(),
        );
        let mut proud = 0;
        for (_, values) in b.t.boxes.iter() {
            for v in values.iter().filter(|v| FIN.strips.contains(&v.tag.site)) {
                let corners = seoul_facades::lower::boxes::corners(&v.piece);
                if corners.iter().all(|c| c[1] > 0.0) {
                    continue;
                }
                for c in corners {
                    assert!(
                        covered(plan(c)),
                        "NEEDLE: a fin strip's corner at {c:?} on no grade part"
                    );
                    assert!(
                        within(&fp, plan(c)),
                        "NEEDLE: a fin strip's corner at {c:?} outside the bound"
                    );
                    proud += usize::from(!inside_hull(&prisms, plan(c)));
                }
            }
        }
        assert!(proud > 0, "NEEDLE: no fin strip reaches past the prisms' outlines");
    }
}

/// `Kit.Lifts.DoorName` and `Kit.Lifts.Seam.name`: the names `LiftBanks.tagLandings` finds a tower bank's landing leaves
/// and seam strip by, under the floor's lobby path (Below's service lifts' `LOBBY` floor: the tower's `Lobby.Heads`).
const DOOR_NAME: [&str; 2] = ["Lifts", "DoorName"];
const SEAM_NAME: [&str; 3] = ["Lifts", "Seam", "name"];
/// The heads' model path, the Below service lift's `LOBBY` lobby under the tower's model.
const HEADS_MODEL: [&str; 2] = ["Lobby", "Heads"];

/// Each tower's Below service lift lands at a door in the heads' shaft wall: in `Lobby.Heads` two leaves named as
/// `tagLandings` reads them and a seam strip between them close the door's whole span, from the hall's floor to the
/// door's head (the heads' wall over the door starts there), in the wall's depth, over a sill through it.
#[test]
fn each_service_lift_landing_is_closed_by_leaves_the_runtime_slides() {
    let kit = Kit::load(&repo()).unwrap();
    let (door_name, seam_name) = (kit.str(&DOOR_NAME).unwrap(), kit.str(&SEAM_NAME).unwrap());
    let v = game_park_support::values().lobby;
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let h = &places()[&tower];
        let heads = ElementId::new(tower, ElementKind::Lobby, HALL, HEADS, 0);
        assert_eq!(g.models[&heads], HEADS_MODEL, "{tower:?}");
        let rows = &g.out.rows[&heads];
        let named = |n: &str| rows.iter().filter(move |r| r.name == Some(n)).collect::<Vec<_>>();
        let (leaves, seams) = (named(door_name), named(seam_name));
        assert_eq!((leaves.len(), seams.len()), (2, 1), "{tower:?}: two leaves and a seam");
        assert!(
            leaves.iter().all(|r| r.flags.collide),
            "{tower:?}: the shut leaves collide"
        );
        let [a, b] = h.door;
        let along = (b - a).normalise().unwrap();
        let length = (b - a).length();
        let mut spans: Vec<[f64; 2]> = leaves
            .iter()
            .chain(&seams)
            .map(|r| {
                let s: Vec<f64> = plan_corners(&r.part).iter().map(|p| (*p - a).dot(along)).collect();
                let z = [
                    r.part.centre.z - r.part.size.z / 2.0,
                    r.part.centre.z + r.part.size.z / 2.0,
                ];
                assert!(
                    z[0].abs() < NEAR && (z[1] - v.lift_door_h).abs() < NEAR,
                    "{tower:?}: {z:?}"
                );
                // Across the wall: inside its depth from the shaft's face.
                let across: Vec<f64> = plan_corners(&r.part)
                    .iter()
                    .map(|p| (*p - a).cross(along).abs())
                    .collect();
                assert!(across.iter().all(|d| *d <= h.wall_t + NEAR), "{tower:?}: {across:?}");
                [
                    s.iter().copied().fold(f64::INFINITY, f64::min),
                    s.iter().copied().fold(f64::NEG_INFINITY, f64::max),
                ]
            })
            .collect();
        spans.sort_by(|p, q| p[0].total_cmp(&q[0]));
        let mut reach = 0.0;
        for s in &spans {
            assert!(s[0] <= reach + NEAR, "{tower:?}: a gap at {reach} in {spans:?}");
            reach = s[1].max(reach);
        }
        assert!(
            spans[0][0].abs() < NEAR && (reach - length).abs() < NEAR,
            "{tower:?}: {spans:?} of {length}"
        );
        let sill = rows
            .iter()
            .filter(|r| r.name == Some(seoul_facades::game::park::lobby::names::name::SILL));
        assert_eq!(sill.count(), 1, "{tower:?}: a sill under the door");
    }
}

/// The core bank's lowest stop is the street, where the hall's floor is open round its shafts: one pit slab floors
/// them, its top the parked car's floor's underside (a car slab under the street), under every shaft's middle, the
/// shafts' walls reaching its foot. No other stop has a pit.
#[test]
fn the_street_lobbys_shafts_stand_on_their_pit() {
    let v = game_park_support::values().lobby;
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let id = ElementId::new(tower, ElementKind::Lobby, HALL, HALL_LIFT, 0);
        let pits: Vec<_> = g.out.rows[&id].iter().filter(|r| is_pit(r)).collect();
        assert_eq!(pits.len(), 1, "{tower:?}: one pit");
        let pit = &pits[0].part;
        let foot = pit.centre.z - pit.size.z / 2.0;
        assert!((pit.size.z - v.car_slab).abs() < NEAR, "{tower:?}: a car slab thick");
        let lobby = g
            .lifts
            .iter()
            .find(|r| r.path == format!("{PATH_ROOT}.{}.Lobby.LiftLobby", tower.key()))
            .unwrap();
        let s = &lobby.stop;
        for i in 0..s.doors {
            let local = s.door1 + s.along * (s.pitch * i as f64) - s.inward * (v.lobby_wall + s.depth / 2.0);
            let p = s.world(Vec3::new(local.x, local.y, foot + pit.size.z / 2.0));
            assert!(holds(pit, p, 0.0), "{tower:?}: shaft {i}'s middle over the pit");
        }
        let shafts = g.out.rows[&id].iter().filter(|r| r.name == Some(SHAFT) && !is_pit(r));
        for r in shafts {
            assert!(
                (r.part.centre.z - r.part.size.z / 2.0 - foot).abs() < NEAR,
                "{tower:?}: a shaft wall to the pit's foot"
            );
        }
        for (other, rows) in &g.out.rows {
            if *other != id {
                assert!(!rows.iter().any(is_pit), "{tower:?}: {other} has a pit");
            }
        }
    }
}

/// The plan area two convex outlines share (each clipped by the other's sides).
fn shared_area(a: &[Vec2], b: &[Vec2]) -> f64 {
    let area2 = |p: &[Vec2]| (0..p.len()).map(|i| p[i].cross(p[(i + 1) % p.len()])).sum::<f64>();
    let ccw = |mut p: Vec<Vec2>| {
        if area2(&p) < 0.0 {
            p.reverse();
        }
        p
    };
    let (mut rest, b) = (ccw(a.to_vec()), ccw(b.to_vec()));
    for i in 0..b.len() {
        let (p, q) = (b[i], b[(i + 1) % b.len()]);
        let side = |v: Vec2| (q - p).cross(v - p);
        let mut out = Vec::new();
        for k in 0..rest.len() {
            let (u, w) = (rest[k], rest[(k + 1) % rest.len()]);
            let (su, sw) = (side(u), side(w));
            if su >= 0.0 {
                out.push(u);
            }
            if (su >= 0.0) != (sw >= 0.0) {
                out.push(u.lerp(w, su / (su - sw)));
            }
        }
        rest = out;
        if rest.len() < 3 {
            return 0.0;
        }
    }
    area2(&rest).abs() / 2.0
}

/// Below's heads against the junction seat (brief 64 item 34.5, the shaft check): no tower door (its clear width from
/// the bay glass 12 into the hall, the house's primary aisle, and its leaves and pulls), passage piece or seat piece
/// shares plan area with a Below service shaft or stair opening (Below's heads fact,
/// `tools/rs/seoul-below/facts/below_heads.json`). Asserted on SKY GATE; GUST's (its third door on its service shaft,
/// until Below moves the shaft behind the door, item 34.5) and NEEDLE's (the seat's floor's edge over the stair's
/// opening) are printed for Below's owner.
#[test]
fn no_seat_piece_or_door_meets_belows_heads() {
    const MIN_AREA: f64 = 1e-6;
    const AISLE: f64 = 12.0;
    let seat = seoul_facades::names::Helper::CollarSeat;
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let p = &places()[&tower];
        let heads = [("shaft", p.shaft.clone()), ("stair", p.stair.clone())];
        let mut pieces: Vec<(String, Vec<Vec2>)> = Vec::new();
        for prim in b.t.prims.iter().filter(|q| q.tag().helper == seat) {
            if let Prim::Prism { pb, .. } = prim {
                let poly = pb.iter().map(|q| b.place.point([q[0], 0.0, q[1]]).plan()).collect();
                pieces.push((format!("seat {:?}", prim.tag()), poly));
            }
        }
        for (_, values) in b.t.boxes.iter() {
            for v in values.iter().filter(|v| v.tag.helper == seat) {
                let pts: Vec<Vec2> = seoul_facades::lower::boxes::corners(&v.piece)
                    .iter()
                    .map(|q| b.place.point(*q).plan())
                    .collect();
                pieces.push((format!("seat {:?}", v.tag), seoul_facades::lower::section::hull(&pts)));
            }
        }
        for (id, rows) in g.out.rows.iter().filter(|(id, _)| id.to_string().ends_with(".1.6.0")) {
            for r in rows {
                let pts: Vec<Vec2> = check::corners(&r.part).iter().map(|q| q.plan()).collect();
                pieces.push((
                    format!("door row {id} {:?}", r.part.tag),
                    seoul_facades::lower::section::hull(&pts),
                ));
            }
        }
        for c in &g.changes {
            if let StudyChange::Doorway {
                kind: "stadium",
                glass,
                centre,
                ..
            } = c
            {
                let into = ((glass[0] + glass[1]) * 0.5 - *centre).normalise().unwrap() * AISLE;
                pieces.push((
                    format!("door at {centre:?}"),
                    vec![glass[0], glass[1], glass[1] + into, glass[0] + into],
                ));
            }
        }
        let mut clashes = Vec::new();
        for (what, poly) in &pieces {
            for (head, outline) in &heads {
                let a = shared_area(poly, outline);
                if a > MIN_AREA {
                    clashes.push(format!("{what} meets the {head} by {a:.3} sq studs"));
                }
            }
        }
        println!(
            "{tower:?}: {} seat pieces and doors against Below's heads, {} clashes {clashes:?}",
            pieces.len(),
            clashes.len()
        );
        if tower == TowerKey::SkyGate {
            assert!(clashes.is_empty(), "{tower:?}: {clashes:?}");
        }
    }
}

/// The passage's floor samples (`towers.joint-floor`'s region) lie in its walkable width: none on a jamb or behind one
/// from the passage's middle (the doors' centres on the bay glass), and some on each side of the middle.
#[test]
fn the_passage_samples_lie_between_the_jambs() {
    /// The step a sight line from a sample to the passage's middle is walked in.
    const SIGHT_STEP: f64 = 0.05;
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let s = b.t.collar_seat.as_ref().unwrap();
        let n = s.doors_plan.len() as f64;
        let middle = s
            .doors_plan
            .iter()
            .fold(Vec2::ZERO, |a, p| a + Vec2::new(p[0], p[1]) * (1.0 / n));
        let jambs: Vec<Vec<Vec2>> = s
            .jambs
            .iter()
            .map(|j| crate_hull(j.iter().map(|p| Vec2::new(p[0], p[1])).collect()))
            .collect();
        assert!(!g.passage.is_empty(), "{tower:?}: no passage samples");
        for p in &g.passage {
            let steps = ((*p - middle).length() / SIGHT_STEP).ceil() as u32;
            for k in 0..=steps {
                let q = p.lerp(middle, f64::from(k) / f64::from(steps.max(1)));
                for j in &jambs {
                    assert!(!inside_hull(j, q), "{tower:?}: the sample {p:?} is on or behind a jamb");
                }
            }
        }
    }
}

/// Each tower door has its two leaves for the doors runtime (`names::doors`): its entrance `<Tower>Door<n>`, one leaf
/// shutting on each side, each built open (its open pose its leaf row's) on the outer track unless it stands stacked at
/// the other post (the inner); shut, the pair stands in the door's line either side of its middle, LEAF_SHORT apart,
/// together filling its clear width but for LEAF_SHORT at the posts.
#[test]
fn each_tower_door_has_its_two_leaves_shutting_across_its_clear_width() {
    use seoul_facades::names::doors;
    let [_, leaf_short, _] = seoul_facades::study::pieces::seat::LEAF;
    for tower in TowerKey::ALL {
        let (b, g) = &towers()[&tower];
        let s = b.t.collar_seat.as_ref().unwrap();
        let dw = s.door[0];
        let plan = |p: &[f64; 2]| Vec2::new(p[0], p[1]);
        // The face's direction (u, along which the leaves' sides count), from two doors' places.
        let last = s.doors.len() - 1;
        let along = ((plan(&s.doors_plan[last]) - plan(&s.doors_plan[0])) * (s.doors[last] - s.doors[0]).signum())
            .normalise()
            .unwrap();
        assert_eq!(g.leaves.len(), 2 * s.doors.len(), "{tower:?}: two leaves a door");
        for (n, door) in s.doors_plan.iter().enumerate() {
            let entrance = doors::entrance(tower.key(), n + 1);
            let middle = plan(door).dot(along);
            let pair: Vec<_> = g.leaves.iter().filter(|l| l.entrance == entrance).collect();
            assert_eq!(pair.len(), 2, "{entrance}");
            let mut sides: Vec<i8> = pair.iter().map(|l| l.side).collect();
            sides.sort_unstable();
            assert_eq!(sides, vec![-1, 1], "{entrance}: one leaf a side");
            for l in &pair {
                let row = &g.out.rows[&l.element][l.rows[0]].part;
                let [yaw, pitch, roll] = row.angles;
                assert_eq!(
                    l.open,
                    [row.centre.x, row.centre.y, row.centre.z, yaw, pitch, roll],
                    "{entrance}: built open"
                );
                let open_side = (Vec2::new(l.open[0], l.open[1]).dot(along) - middle).signum();
                let stacked = open_side != f64::from(l.side);
                let track = if stacked {
                    doors::TRACK_INNER
                } else {
                    doors::TRACK_OUTER
                };
                assert_eq!(l.track, track, "{entrance}: side {} track", l.side);
                let shut = Vec2::new(l.closed[0], l.closed[1]).dot(along) - middle;
                assert!(
                    (shut - f64::from(l.side) * dw / 4.0).abs() < 1e-6,
                    "{entrance}: side {} shut at {shut}",
                    l.side
                );
                assert!(
                    (l.closed[2] - l.open[2]).abs() < 1e-9,
                    "{entrance}: shut at its open height"
                );
            }
            let leaf_l = g.out.rows[&pair[0].element][pair[0].rows[0]].part.size.x;
            assert!(
                (dw / 2.0 - leaf_l - leaf_short).abs() < 1e-6,
                "{entrance}: the pair LEAF_SHORT apart"
            );
        }
    }
}
