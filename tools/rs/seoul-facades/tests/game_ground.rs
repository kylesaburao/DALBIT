//! G3's tests: the towers' ground level and stops (brief 64 package G3; the plan's section 8). Run with
//! `cargo test -p seoul-facades --test game_ground`.
//!
//! The fixture is each tower's site and collar bay as the study's export records them (`tests/fixtures/<tower>.json`
//! `meta.site` and `meta.collarBay` on the wave-1 stack), and the storey rule's values from their homes. The study's
//! collar pieces the walks and the intrusion test meet (its piers, glass, slab and plinth) are drawn here as the study
//! draws them (`collar`, html lines 420 to 473), since the study's builders join the game layer with the stack.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::ground::check::{self, walks};
use seoul_facades::game::ground::{
    Edge, Ground, M_LIFT, StadiumBay, StoreyRule, StudyChange, chamfer_rect, edges, layout,
};
use seoul_facades::lower::place::Placement;
use seoul_facades::lower::prim::Prim;
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::{PieceTag, Tagged, Tower};

/// `context_plan.py` `M_PER_STUD` and `ALTITUDE_M`, and `Kit.Lifts.LOWER`.
const STOREY: StoreyRule = StoreyRule {
    m_per_stud: 0.3,
    lower_storey: 150.0,
    altitude_m: 600.0,
};
/// `Kit.Lifts.TowerFloors.LegTerrace1` to `LegTerrace6`'s storeys (G5, 2e9261533).
const LEG_STOREYS: [u32; 6] = [139, 147, 155, 163, 171, 179];
/// The study's collar (html lines 420 to 473): the glass's top, the plinth's top, the slab, the pier's centre height,
/// distance out, width, height and depth, a main side's bay, the recess and the collar's projection.
const GLASS_TOP: f64 = 110.0;
const PLINTH_TOP: f64 = 12.0;
const SLAB: [f64; 2] = [88.0, 110.0];
const PIER: [f64; 5] = [50.0, 12.5, 20.0, 76.0, 25.0];
const BAY: f64 = 75.0;
const REC: f64 = 18.0;
const PROUD: f64 = 25.0;
const PIER_HALF: f64 = 10.0;

/// Each tower's site (centre, yaw) and collar bay (`meta.site`, `meta.collarBay`: its edge, bays, the return piers,
/// the returns and the junction bay), block 0's size, and its builder and collar call's html line.
fn fixture(tower: TowerKey) -> (Placement, StadiumBay, [f64; 2], Builder, u32) {
    let (centre, yaw, n, ur1, r, size, builder, site) = match tower {
        TowerKey::Gust => (
            [1460.116, 231.491],
            29.072,
            6.0,
            421.0,
            [81.83333333333333, 349.1666666666667],
            [560.0, 430.0],
            Builder::Gust,
            633,
        ),
        TowerKey::Needle => (
            [2252.067, -200.0],
            270.0,
            5.0,
            375.0,
            [87.0, 298.0],
            [550.0, 550.0],
            Builder::Needle,
            793,
        ),
        TowerKey::SkyGate => (
            [1468.864, -616.338],
            -209.037,
            6.0,
            436.5,
            [84.41666666666667, 362.0833333333333],
            [565.0, 395.0],
            Builder::Gate,
            920,
        ),
    };
    let bay = StadiumBay {
        i: 6,
        n,
        j0: 0.0,
        j1: n,
        ur0: 10.0,
        ur1,
        r0: r[0],
        r1: r[1],
    };
    (
        Placement {
            tower,
            centre,
            yaw_deg: yaw,
        },
        bay,
        size,
        builder,
        site,
    )
}

/// A tag of the collar's call.
fn tag(builder: Builder, site: u32, call: u32) -> PieceTag {
    PieceTag {
        builder,
        helper: Helper::Collar,
        site,
        call,
    }
}

/// The study's `fbox` matrix on `f` with no turn (column-major).
fn fbox(f: &Edge, u: f64, y: f64, d: f64, w: f64, h: f64, t: f64) -> [f64; 16] {
    let p = f.at(u, d);
    [
        f.e[0] * w,
        0.0,
        f.e[1] * w,
        0.0,
        0.0,
        h,
        0.0,
        0.0,
        f.n[0] * t,
        0.0,
        f.n[1] * t,
        0.0,
        p[0],
        y,
        p[1],
        1.0,
    ]
}

/// The study's collar pieces the ground level meets: the piers off the drum face, the hall's glass, the slab and the
/// plinth (over the collar's whole outline).
fn collar(tower: TowerKey) -> (Tower, Vec<Prim>) {
    let (_, bay, [w, d], builder, site) = fixture(tower);
    let fs = edges(&chamfer_rect(w, d, 0.15, 0.0));
    let mut t = Tower::new();
    let mut prims = Vec::new();
    let mut call = 0;
    let mut next = || {
        call += 1;
        tag(builder, site, call)
    };
    let [py, pd, pw, ph, pt] = PIER;
    for f in fs.iter().filter(|f| f.i != bay.i) {
        let n = if f.main { (f.l / BAY).round().max(1.0) } else { 1.0 };
        for j in 0..=(n as u32) {
            let m = fbox(f, f.l * f64::from(j) / n, py, pd, pw, ph, pt);
            t.boxes.entry(Mat::Stone).push(Tagged { piece: m, tag: next() });
        }
    }
    for f in &fs {
        let runs = if f.i == bay.i {
            vec![
                [0.0, bay.r0 - PIER_HALF, 0.0],
                [bay.r0 - PIER_HALF, bay.r1 + PIER_HALF, -REC],
                [bay.r1 + PIER_HALF, f.l, 0.0],
            ]
        } else {
            vec![[0.0, f.l, 0.0]]
        };
        for [u0, u1, dd] in runs {
            let (a, b) = (f.at(u0, dd), f.at(u1, dd));
            let p = [
                [a[0], 0.0, a[1]],
                [b[0], 0.0, b[1]],
                [b[0], GLASS_TOP, b[1]],
                [a[0], GLASS_TOP, a[1]],
            ];
            prims.push(Prim::Quad {
                mat: Mat::Glass0,
                tag: next(),
                p,
            });
        }
    }
    let o: Vec<[f64; 2]> = (0..fs.len())
        .map(|k| {
            let (f, p) = (&fs[k], &fs[(k + fs.len() - 1) % fs.len()]);
            let s = PROUD / (1.0 + p.n[0] * f.n[0] + p.n[1] * f.n[1]);
            [f.a[0] + (p.n[0] + f.n[0]) * s, f.a[1] + (p.n[1] + f.n[1]) * s]
        })
        .collect();
    for [y0, y1] in [[0.0, PLINTH_TOP], SLAB] {
        prims.push(Prim::Prism {
            mat: Mat::Stone,
            tag: next(),
            pb: o.clone(),
            pt: o.clone(),
            y0,
            y1,
            caps: true,
            glass: None,
        });
    }
    (t, prims)
}

/// The tower's ground level over its collar pieces.
fn ground(tower: TowerKey) -> Ground {
    let (place, bay, ..) = fixture(tower);
    let (t, prims) = collar(tower);
    layout(tower, &t, &prims, &bay, &place, &STOREY).unwrap()
}

#[test]
fn every_lift_path_resolves_to_a_lift_lobby_model() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        assert!(!g.lifts.is_empty(), "{tower:?}");
        for row in &g.lifts {
            let found = g.models.iter().any(|(id, path)| {
                path.last() == Some(&M_LIFT)
                    && row.path == format!("Workspace.DalbitSeoul.Towers.{}.{}", tower.key(), path.join("."))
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
                        "{tower:?} {:?}: {} and {} stand on two walls",
                        wall,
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
            .all(|id| !(id.kind == ElementKind::Lobby && id.b == 0)),
        "lobby.0 is L5's park lobby"
    );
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
            let r = walks(&g, from, width, &ends);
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

/// GUST's and NEEDLE's below-street heads (Below's landing, today's `Lobby.Heads`) stand across the study's junction bay
/// glass, set back 18 behind the drum face: the one kind of intrusion, reported for b6.
#[test]
fn nothing_enters_a_study_solid_but_the_plinth() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let heads = ElementId {
            tower,
            kind: ElementKind::Lobby,
            b: 1,
            f: 4,
            t: 0,
        };
        let head_tags: Vec<PieceTag> = g
            .out
            .rows
            .get(&heads)
            .into_iter()
            .flatten()
            .map(|r| r.part.tag)
            .collect();
        let hits: Vec<_> = g
            .changes
            .iter()
            .filter(|c| match c {
                StudyChange::Intrusion { row, .. } => !head_tags.contains(row),
                _ => false,
            })
            .collect();
        assert!(hits.is_empty(), "{tower:?}: {} intrusions: {hits:?}", hits.len());
    }
}

#[test]
fn a_study_solid_in_the_hall_is_found() {
    let tower = TowerKey::Needle;
    let (place, bay, _, builder, site) = fixture(tower);
    let (mut t, prims) = collar(tower);
    // A study box at the hall's middle, on its floor.
    let m = [
        10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 0.0, -1.0, 0.0, 1.0,
    ];
    t.boxes.entry(Mat::Stone).push(Tagged {
        piece: m,
        tag: tag(builder, site, 0),
    });
    let g = layout(tower, &t, &prims, &bay, &place, &STOREY).unwrap();
    let base = check::intrusions(&g.out, &Tower::new(), &prims, &place).unwrap().len();
    assert!(
        g.changes
            .iter()
            .filter(|c| matches!(c, StudyChange::Intrusion { .. }))
            .count()
            > base
    );
}

#[test]
fn the_plinth_band_is_the_collar_outside_the_glass() {
    for tower in TowerKey::ALL {
        let g = ground(tower);
        let (_, bay, [w, d], ..) = fixture(tower);
        let poly = chamfer_rect(w, d, 0.15, 0.0);
        let area = |p: &[[f64; 2]]| {
            (0..p.len())
                .map(|i| p[i][0] * p[(i + 1) % p.len()][1] - p[(i + 1) % p.len()][0] * p[i][1])
                .sum::<f64>()
                .abs()
                / 2.0
        };
        let fs = edges(&poly);
        let o: Vec<[f64; 2]> = (0..fs.len())
            .map(|k| {
                let (f, p) = (&fs[k], &fs[(k + fs.len() - 1) % fs.len()]);
                let s = PROUD / (1.0 + p.n[0] * f.n[0] + p.n[1] * f.n[1]);
                [f.a[0] + (p.n[0] + f.n[0]) * s, f.a[1] + (p.n[1] + f.n[1]) * s]
            })
            .collect();
        let ring = area(&o) - area(&poly) - (bay.ur1 - bay.ur0) * PROUD;
        let band = g.changes.iter().find_map(|c| match c {
            StudyChange::PlinthBand {
                band_area, study_area, ..
            } => Some((*band_area, *study_area)),
            _ => None,
        });
        let cut = g.changes.iter().find_map(|c| match c {
            StudyChange::EntranceCut { area, .. } => Some(*area),
            _ => None,
        });
        let ((band, study), cut) = (band.unwrap(), cut.unwrap());
        assert!(
            (band + cut - ring).abs() < 1e-6 * ring,
            "{tower:?}: band {band} + cut {cut} against {ring}"
        );
        assert!(
            study > band,
            "{tower:?}: the study's plinth {study} covers the hall too"
        );
    }
}
