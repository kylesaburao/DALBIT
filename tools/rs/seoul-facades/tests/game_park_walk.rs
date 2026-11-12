//! L5's park as a place to walk, checked over a grid on SKY GATE's ledge (`build_gate_segments` then `build_park`, with
//! `game::park`'s rows, unturned): a point stands on the highest floor over it (the ledge's slab, the park's surfaces
//! and the package's treads), it is a walk where that floor is one (`WALK_SITES`, the treads, the bare slab), and a
//! piece blocks it where it reaches above the floor by more than a riser from below a riser up (posts, benches, the
//! guards, the legs, the lobby's walls; never the study's core block, which the lobby replaces, nor the glass front).
//!
//! - **Continuous walks:** from the lift lobby's hall (the stop's teleport point) a flood over neighbouring walk points,
//!   a grid step apart (the plan's section 14: no gap over 0.5 on a path) and at most a riser apart in height
//!   (`studio/Workspace.README.lua` section 2), reaches the front of every bench, the jeongja's floor and the deck. The
//!   stepping stones are a chain (`studio/context/skygarden_plan.py`'s walk check): landing, stones and plinth each at
//!   most `STONE_GAP` apart at the study's scale and a riser in height.
//! - **Guarded edges** (the guards with the package's pieces at their ends): no reached point has a neighbour with no floor, or a floor two risers or more below it
//!   (`skygarden_plan.py`'s `check_drops`), and each guard's rail stands at least Plan.BALUSTRADE_H over the highest
//!   walk it protects (in each column along it, the first reached surface above the bare slab going in from it).
//!
//! - **Closers clear of other planes:** the guards' closing pieces share no face plane across looks (`towers.coplanar`
//!   over them), and each closing kerb stands a set (`Kit.Detail.COPLANAR_SET`) over its guard's foot, where the
//!   forecourt paving's underside lies (brief 64 item 28, the director's ruling 4).
//!
//! Run: `cargo test -p seoul-facades --test game_park_walk` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use std::collections::VecDeque;

use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_facades::checks::Values;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar};
use seoul_facades::game::GameRow;
use seoul_facades::game::park::guards::PIECES;
use seoul_facades::game::park::{ParkBox, ParkOut, WALK_SITES, garden, lobby_element, park, park_boxes};
use seoul_facades::lower::PartRow;
use seoul_facades::lower::boxes::study_boxes;
use seoul_facades::names::{Builder, Mat};
use seoul_facades::study::gate::build_gate_segments;
use seoul_facades::study::park::{PS, PY, build_park, site};
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::{Prim, Tower};
use support::grid::{Foot, G, Grid, Solid, of_box, of_row};
use support::{balustrade_h, riser, stone_gap, unturned, values};

/// Any seed: the ledge, the legs' foot and the park don't depend on the frames' draws.
const SEED: u32 = 1;
/// Heights computed two ways agree this closely.
const CLOSE: f64 = 1e-6;
/// The ledge's floor sites that aren't walks: lawns, stone terraces, the pool's bed and water.
const PLANTED: [u32; 4] = [site::BEDS, site::BODIES, site::POOL_BED, site::WATER];

/// The ledge, the park and its game rows.
struct Site {
    grid: Grid,
    boxes: Vec<ParkBox>,
    park: ParkOut,
}

fn site_grid() -> Site {
    let mut t = Tower::default();
    let mut rng = Lcg(SEED);
    build_gate_segments(&mut t, &mut rng).unwrap();
    build_park(&mut t, &mut rng).unwrap();
    let boxes = park_boxes(&t);
    let park = park(&t, &unturned(), &values()).unwrap();
    let riser = riser();
    // The ledge: the soffit slab whose top is the park's ground.
    let ledge: Vec<Solid> = t
        .prims
        .iter()
        .filter_map(|p| match p {
            Prim::Prism {
                mat: Mat::Soffit,
                pb,
                y0,
                y1,
                ..
            } if (y1 - PY).abs() < CLOSE => Some(Solid {
                foot: Foot::Poly(pb.clone()),
                y: [*y0, *y1],
            }),
            _ => None,
        })
        .collect();
    assert_eq!(ledge.len(), 1, "one slab under the park");
    let (lo, hi) = ledge[0].bounds();
    let (nx, nz) = (((hi[0] - lo[0]) / G) as usize + 1, ((hi[1] - lo[1]) / G) as usize + 1);
    let mut grid = Grid {
        x0: lo[0],
        z0: lo[1],
        nx,
        nz,
        level: vec![None; nx * nz],
        walk: vec![false; nx * nz],
        blocked: vec![false; nx * nz],
    };
    // Floors, lowest first so the highest wins: the slab, then the park's surfaces and the treads.
    let garden = &park.out.rows[&seoul_facades::game::park::garden(&unturned())];
    let mut floors: Vec<(Solid, bool)> = vec![(ledge.into_iter().next().unwrap(), true)];
    for b in &boxes {
        if WALK_SITES.contains(&b.site()) || PLANTED.contains(&b.site()) {
            floors.push((of_box(b), WALK_SITES.contains(&b.site())));
        }
    }
    floors.extend(
        garden
            .iter()
            .filter(|r| r.part.tag.site == site::STAIRS)
            .map(|r| (of_row(r), true)),
    );
    for (s, walk) in &floors {
        for k in grid.points(s) {
            if grid.level[k].is_none_or(|l| s.y[1] > l + CLOSE) {
                grid.level[k] = Some(s.y[1]);
                grid.walk[k] = *walk;
            }
        }
    }
    // Obstacles: the park's other pieces but the core block and the glass front, SKY GATE's other boxes and prisms near
    // the ledge, and the lobby's colliding rows.
    let mut solids: Vec<Solid> = boxes
        .iter()
        .filter(|b| {
            let s = b.site();
            !WALK_SITES.contains(&s)
                && !PLANTED.contains(&s)
                && s != site::CORE_GLASS
                && !park.replaced.contains(&b.tag)
        })
        .map(of_box)
        .collect();
    for b in study_boxes(&t).iter().filter(|b| b.tag.builder != Builder::Park) {
        let half: [f64; 3] = std::array::from_fn(|k| (0..3).map(|c| b.m[c * 4 + k].abs()).sum::<f64>() / 2.0);
        let mid: [f64; 3] = std::array::from_fn(|k| b.m[12 + k]);
        solids.push(Solid {
            foot: Foot::Rect(
                [mid[0] - half[0], mid[2] - half[2]],
                [mid[0] + half[0], mid[2] + half[2]],
            ),
            y: [mid[1] - half[1], mid[1] + half[1]],
        });
    }
    for p in &t.prims {
        if let Prim::Prism { pb, y0, y1, tag, .. } = p
            && tag.builder != Builder::Park
            && *y1 > PY + CLOSE
        {
            solids.push(Solid {
                foot: Foot::Poly(pb.clone()),
                y: [*y0, *y1],
            });
        }
    }
    let lobby = &park.out.rows[&lobby_element(&unturned())];
    solids.extend(lobby.iter().filter(|r| r.flags.collide).map(of_row));
    let ends: Vec<&GameRow> = garden.iter().filter(|r| r.part.tag.site == site::GUARDS).collect();
    println!("guard end pieces: {}", ends.len());
    solids.extend(ends.into_iter().map(of_row));
    for s in &solids {
        for k in grid.points(s) {
            if let Some(l) = grid.level[k]
                && s.y[0] < l + riser - CLOSE
                && s.y[1] > l + riser + CLOSE
            {
                grid.blocked[k] = true;
            }
        }
    }
    Site { grid, boxes, park }
}

/// The flood from the lobby, with the stepping stones' chain.
fn reached(s: &Site) -> Vec<bool> {
    let g = &s.grid;
    let ok = |k: usize| g.walk[k] && !g.blocked[k];
    let stop = s.park.stop.as_ref().unwrap();
    let start = g.index([stop.teleport.x, -stop.teleport.y]).unwrap();
    assert!(ok(start), "the lobby's hall is no walk");
    let mut seen = vec![false; g.level.len()];
    let mut queue = VecDeque::from([start]);
    seen[start] = true;
    let mut jumped = false;
    loop {
        while let Some(k) = queue.pop_front() {
            for n in g.neighbours(k).flatten() {
                let step = (g.level[n].unwrap_or(f64::INFINITY) - g.level[k].unwrap_or(0.0)).abs();
                if !seen[n] && ok(n) && step <= riser() + CLOSE {
                    seen[n] = true;
                    queue.push_back(n);
                }
            }
        }
        if jumped {
            break;
        }
        jumped = true;
        // The stones: from the reached landing over each stone to the plinth.
        let pick = |st: u32| s.boxes.iter().filter(move |b| b.site() == st);
        let landing = pick(site::LANDING).next().unwrap();
        assert!(any_in(s, &seen, landing), "the pool's landing is not reached");
        let mut chain = vec![landing];
        chain.extend(pick(site::STONES));
        chain.push(pick(site::PLINTH).next().unwrap());
        for pair in chain.windows(2) {
            let gap = (0..3)
                .filter(|&k| k != 1)
                .map(|k| {
                    (pair[0].lo[k] - pair[1].hi[k])
                        .max(pair[1].lo[k] - pair[0].hi[k])
                        .max(0.0)
                })
                .map(|d| d * d)
                .sum::<f64>()
                .sqrt();
            assert!(
                gap <= stone_gap() * PS + CLOSE,
                "stones {:?} and {:?} {gap} apart",
                pair[0].tag,
                pair[1].tag
            );
            assert!((pair[0].top() - pair[1].top()).abs() <= riser() + CLOSE);
        }
        let plinth = chain[chain.len() - 1];
        for k in g.points(&of_box(plinth)) {
            if !seen[k] && ok(k) {
                seen[k] = true;
                queue.push_back(k);
            }
        }
    }
    seen
}

fn any_in(s: &Site, seen: &[bool], b: &ParkBox) -> bool {
    s.grid.points(&of_box(b)).into_iter().any(|k| seen[k])
}

#[test]
fn every_bench_the_pavilion_and_the_deck_are_reached_from_the_lobby() {
    let s = site_grid();
    let seen = reached(&s);
    let g = &s.grid;
    for b in s
        .boxes
        .iter()
        .filter(|b| b.site() == site::BENCHES && b.mat == Mat::Oak)
    {
        // Its front, the way its Seats face, a grid step past the board.
        let c = b.centre();
        let front = if b.hi[0] - b.lo[0] >= b.hi[2] - b.lo[2] {
            [c[0], b.hi[2] + G]
        } else {
            [b.hi[0] + G, c[2]]
        };
        let k = g.index(front).unwrap();
        assert!(seen[k], "bench {:?}'s front at {front:?} is not reached", b.tag);
    }
    let pick = |st: u32| s.boxes.iter().find(|b| b.site() == st).unwrap();
    assert!(
        any_in(&s, &seen, pick(site::FLOOR)),
        "the jeongja's floor is not reached"
    );
    assert!(any_in(&s, &seen, pick(site::DECK)), "the deck is not reached");
    println!(
        "reached {} of {} points",
        seen.iter().filter(|&&r| r).count(),
        seen.len()
    );
}

#[test]
fn every_reached_edge_over_a_drop_is_guarded() {
    let s = site_grid();
    let seen = reached(&s);
    let g = &s.grid;
    let (mut worst, mut at): (f64, [f64; 2]) = (0.0, [0.0; 2]);
    for k in (0..seen.len()).filter(|&k| seen[k]) {
        let l = g.level[k].unwrap();
        // A blocked neighbour is a wall or a guard, not an edge.
        for n in g.neighbours(k).filter(|n| n.is_none_or(|n| !g.blocked[n])) {
            let below = n.and_then(|n| g.level[n]).map(|m| l - m);
            assert!(
                below.is_some(),
                "a reached point at {:?} beside no floor",
                g.at(k % g.nx, k / g.nx)
            );
            if below.is_some_and(|b| b > worst) {
                (worst, at) = (below.unwrap_or(0.0), g.at(k % g.nx, k / g.nx));
            }
        }
    }
    assert!(
        worst < 2.0 * riser(),
        "a drop of {worst} beside a reached walk at {at:?}"
    );
    // Each guard's rail over the walk it protects.
    let rails: Vec<&ParkBox> = s
        .boxes
        .iter()
        .filter(|b| b.site() == site::GUARDS && b.mat == Mat::SigRail)
        .collect();
    assert!(!rails.is_empty());
    for glass in s
        .boxes
        .iter()
        .filter(|b| b.site() == site::GUARDS && b.mat == Mat::Bglass)
    {
        let rail = rails
            .iter()
            .find(|r| (r.centre()[2] - glass.centre()[2]).abs() < CLOSE)
            .unwrap();
        // The walk it protects: in each grid column along it, the first reached surface above the bare slab going in
        // from the glass toward the park.
        let inward = -glass.centre()[2].signum();
        let mut top = f64::NEG_INFINITY;
        let mut x = glass.lo[0];
        while x <= glass.hi[0] {
            let mut z = glass.centre()[2];
            while let Some(k) = g.index([x, z]) {
                let l = g.level[k].unwrap_or(PY);
                if seen[k] && l > PY + CLOSE {
                    top = top.max(l);
                    break;
                }
                z += inward * G;
            }
            x += G;
        }
        assert!(top.is_finite(), "no reached walk beside the guard {:?}", glass.tag);
        let over = rail.top() - top;
        assert!(
            over >= balustrade_h() - CLOSE,
            "guard {:?}: rail {over} over the walk",
            glass.tag
        );
        println!(
            "guard {:?}: rail {over:.2} over the highest walk beside it",
            glass.tag.call
        );
    }
    println!("largest drop beside a reached walk: {worst:.3}");
}

/// The guards' closing pieces share no face plane across looks, and each closing kerb's foot is a set over its guard's
/// (the module doc). Catches a closer laid back in its rail's, kerb's or the paving's plane.
#[test]
fn the_guard_closers_share_no_plane_across_looks() {
    let mut t = Tower::default();
    let mut rng = Lcg(SEED);
    build_gate_segments(&mut t, &mut rng).unwrap();
    build_park(&mut t, &mut rng).unwrap();
    let boxes = park_boxes(&t);
    let p = park(&t, &unturned(), &values()).unwrap();
    let id = garden(&unturned());
    let closers: Vec<PartRow> = p.out.rows[&id]
        .iter()
        .filter(|r| r.part.tag.site == site::GUARDS)
        .map(|r| r.part.clone())
        .collect();
    assert!(!closers.is_empty(), "the guards' ends are closed");
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let kit = Kit::load(&repo).unwrap();
    let looks = Looks::load(&repo, &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(&kit).unwrap().coplanar_tol;
    let out = coplanar(&[(id, &closers[..])], tol, &look, COUNT_TEXTURED_SAME_FINISH).unwrap();
    assert!(out.iter().all(|o| o.passed), "{out:?}");
    let foot = boxes
        .iter()
        .filter(|b| b.site() == site::GUARDS)
        .map(|b| b.lo[1])
        .fold(f64::INFINITY, f64::min);
    let kerb = FinishKey::parse(PIECES[2].1).unwrap();
    for r in closers.iter().filter(|r| r.finish == kerb) {
        let z0 = r.centre.z - r.size.z / 2.0;
        assert!(
            (z0 - (foot + values().lobby.set)).abs() < CLOSE,
            "a closing kerb's foot at {z0}"
        );
    }
}
