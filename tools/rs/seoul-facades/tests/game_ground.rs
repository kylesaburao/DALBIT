//! G3's tests: the towers' ground level and stops (brief 64 package G3; the plan's section 8), on the three towers as
//! the port builds them (each from its fixture's `seedStart`, placed on its site), with today's lobby read from the
//! committed Towers pages and the storey rule's values from their homes. Run with
//! `cargo test -p seoul-facades --test game_ground`; the walk test is slow unoptimised (a test opt-level shortens it).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::sync::OnceLock;

use geom::Vec2;
use kit::Kit;
use pysource::PySource;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::ground::check::{self, is_junction_glow, is_plinth, walks};
use seoul_facades::game::ground::today::{self, PartName, Sub, Today};
use seoul_facades::game::ground::{Ground, M_LIFT, StoreyRule, StudyChange, layout};
use seoul_facades::lower::Placement;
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

/// Today's lobbies, read once.
fn todays() -> &'static BTreeMap<TowerKey, Today> {
    static TODAY: OnceLock<BTreeMap<TowerKey, Today>> = OnceLock::new();
    TODAY.get_or_init(|| today::read(&repo().join(CONTEXT)).unwrap())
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
        TowerKey::ALL
            .into_iter()
            .map(|tower| {
                let b = built(tower);
                let g = layout(&b.t, &b.bay, &b.place, &todays()[&tower], &rule).unwrap();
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
fn today_is_read_from_the_towers_pages() {
    for tower in TowerKey::ALL {
        let t = &todays()[&tower];
        for sub in [Sub::Core, Sub::LiftLobby, Sub::Fitout, Sub::Heads] {
            assert!(t.rows.iter().any(|r| r.sub == sub), "{tower:?}: no {sub:?} rows");
        }
        let zones = t.rows.iter().filter(|r| r.name == Some(PartName::LiftHallZone)).count();
        assert_eq!(zones, 1, "{tower:?}: one lift hall zone");
        assert!(t.lift.inward == 1.0 || t.lift.inward == -1.0, "{tower:?}");
        assert_eq!(
            t.lift.call_panel[0], t.lift.face_x,
            "{tower:?}: the call panel is on the wall"
        );
        assert!(area(&t.entrance) > 0.0 && area(&t.stair_open) > 0.0 && area(&t.shaft) > 0.0);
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
                assert!(r.inward == 1.0 || r.inward == -1.0, "{tower:?} {}", r.floor);
                assert_eq!(
                    r.call_panel[0], r.face_x,
                    "{tower:?} {}: the call panel is on the wall",
                    r.floor
                );
                assert!(r.inward * (r.directory[0] - r.face_x) >= 0.0, "{tower:?} {}", r.floor);
                for (x, y) in [
                    (r.face_x, a.face_x),
                    (r.inward, a.inward),
                    (r.door1_y, a.door1_y),
                    (r.call_panel[1], a.call_panel[1]),
                    (r.directory[1], a.directory[1]),
                ] {
                    assert!(
                        (x - y).abs() < 1e-9,
                        "{tower:?} {wall:?}: {} and {} stand on two walls",
                        a.floor,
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
            let tp = geom::Vec3::new(row.teleport[0], row.teleport[1], row.z);
            assert!(
                v.holds(tp),
                "{tower:?} {}: the lift's teleport is outside its stop",
                row.floor
            );
        }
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

/// Whether a plan point lies within the recorded opening `at` (its span along the face, any depth through it).
fn in_opening(p: Vec2, at: &[Vec2; 2]) -> bool {
    let along = at[1] - at[0];
    let t = (p - at[0]).dot(along) / along.dot(along);
    (0.0..=1.0).contains(&t)
}

/// Every intrusion the ground level leaves: GUST's and NEEDLE's below-street heads (Below's landing, today's
/// `Lobby.Heads`) across the study's junction-bay glass, recorded for the director (b6's call 2), and the rows through a
/// recorded opening, which the opening's owner cuts. Nothing else enters a study solid.
#[test]
fn nothing_enters_a_study_solid_but_the_recorded_ones() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let heads = ElementId::new(tower, ElementKind::Lobby, HALL, HEADS, 0);
        let head_tags: Vec<PieceTag> = g
            .out
            .rows
            .get(&heads)
            .into_iter()
            .flatten()
            .map(|r| r.part.tag)
            .collect();
        let openings: Vec<[Vec2; 2]> = g
            .changes
            .iter()
            .filter_map(|c| match c {
                StudyChange::Opening { at, .. } => Some(*at),
                _ => None,
            })
            .collect();
        let through = |tag: &PieceTag| {
            g.out
                .rows
                .values()
                .flatten()
                .filter(|r| r.part.tag == *tag)
                .any(|r| openings.iter().any(|o| in_opening(r.part.centre.plan(), o)))
        };
        let hits: Vec<_> = g
            .changes
            .iter()
            .filter(|c| match c {
                StudyChange::Intrusion { row, .. } => !head_tags.contains(row) && !through(row),
                _ => false,
            })
            .collect();
        assert!(hits.is_empty(), "{tower:?}: {} intrusions: {hits:?}", hits.len());
    }
}

#[test]
fn a_study_solid_in_the_hall_is_found() {
    let tower = TowerKey::Needle;
    let (b, g) = &towers()[&tower];
    let before = g
        .changes
        .iter()
        .filter(|c| matches!(c, StudyChange::Intrusion { .. }))
        .count();
    let mut t = b.t.clone();
    // A study box in the hall over the lift teleport, on its floor.
    let tp = g.lifts[0].teleport;
    let at = b.place;
    let (s, c) = at.yaw_deg.to_radians().sin_cos();
    let (dx, dy) = (tp[0] - at.centre[0], tp[1] - at.centre[1]);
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
    let after = check::intrusions(&g.out, &t, &b.place).len();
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
            "{tower:?}: {rows} ground rows in {} elements, {} lights, {} lift rows, {} stops, {} fit-out rows cleared, \
             {} intrusions: {intrusions:?}",
            g.out.rows.len(),
            g.out.lights.values().map(Vec::len).sum::<usize>(),
            g.lifts.len(),
            g.stops.len(),
            g.cleared.len(),
            intrusions.len()
        );
    }
}
