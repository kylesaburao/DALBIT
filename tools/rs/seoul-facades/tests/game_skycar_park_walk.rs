//! The Sky Garden's bay as a place to walk (brief 68; skygate-sky's terms), on SKY GATE's ledge as `game_park_walk`
//! checks the park (`build_gate_segments` then `build_park`, unturned), with the sky car's switch on, built as the run
//! builds them: the tower lowered (`lower::lower`), the gated guard's lowered rows parted at the gate
//! (`game::park::guards::gate_split`), the park's rows, then the bay's rows (`game::skycar::bays`) placed against all
//! of those. The gate and the ledge deck ship under the one switch, so they are checked together:
//!
//! - **Through the gate:** from the lift lobby's hall, the flood over neighbouring walk points (a grid step apart, at
//!   most a riser apart in height) crosses the gate's threshold onto the deck.
//! - **No step at the gate** (brief 68 item 87, "Fill it level"): along the gate's middle, from the observation deck's
//!   oak to the bay's deck, every point's floor stands at the deck's height: the gate's stone fills the strip the page
//!   leaves at the ledge.
//! - **Guarded:** no reached point has a neighbour with no floor or a floor two risers or more below it, the 0.3 gap
//!   between the park's guard and each deck side guard included (each box obstacle grown half a grid step, so a gap
//!   narrower than the grid's step, where no player fits, is closed); each of the deck's guards' rails stands at least
//!   Plan.BALUSTRADE_H over the deck.
//! - **No shared planes:** the gate's posts, caps, blocks and threshold, the six runs of the gated guard, the guard's
//!   closers and the observation deck's oak share no face plane a player could see (`towers.coplanar`, with the bay's seats as the run declares them).
//!
//! Run: `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_park_walk` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use std::collections::{BTreeMap, VecDeque};

use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_facades::checks::Values as CheckValues;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar_seated};
use seoul_facades::game::GameRow;
use seoul_facades::game::junction::Switch;
use seoul_facades::game::park::guards::{gate_split, gated};
use seoul_facades::game::park::{ParkOut, WALK_FLAGS, WALK_SITES, garden, lobby_element, park, park_boxes};
use seoul_facades::game::skycar::build::{element, seats};
use seoul_facades::game::skycar::frame::Bay;
use seoul_facades::game::skycar::table::{group, table};
use seoul_facades::game::skycar::values::Values;
use seoul_facades::game::skycar::{BaysInputs, BaysOut, bays, park_gate};
use seoul_facades::lower::boxes::study_boxes;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, PartRow, Placement, lower};
use seoul_facades::names::{Builder, ElementId, Mat};
use seoul_facades::study::gate::build_gate_segments;
use seoul_facades::study::park::{PY, build_park, site};
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::{PieceTag, Prim, Tower};
use support::grid::{Foot, G, Grid, Solid, of_box, of_row};
use support::{balustrade_h, repo, riser, unturned, values};

/// Any seed: the ledge, the legs' foot and the park don't depend on the frames' draws.
const SEED: u32 = 1;
/// Heights computed two ways agree this closely.
const CLOSE: f64 = 1e-6;
/// The ledge's floor sites that aren't walks.
const PLANTED: [u32; 4] = [site::BEDS, site::BODIES, site::POOL_BED, site::WATER];

/// The tower and its rows as the run makes them (module doc).
struct Made {
    t: Tower,
    park: ParkOut,
    /// The gated guard's study pieces.
    gated: Vec<PieceTag>,
    /// The lowered rows, the gated guard's parted at the gate.
    lowered: Vec<GameRow>,
    bay: BaysOut,
}

/// The set-back's Kit values.
fn coplanar_values() -> Coplanar {
    Coplanar::read(&Kit::load(&repo()).unwrap()).unwrap().0
}

/// The bay's inputs on `t` placed by `place` against `fixed`.
fn bay_inputs<'a>(t: &'a Tower, place: &'a Placement, fixed: &'a [&'a PartRow], v: &'a Values) -> BaysInputs<'a> {
    BaysInputs {
        bays: Switch::On,
        t,
        tower: Bay::SkyGarden.tower(),
        place,
        fixed,
        coplanar: coplanar_values(),
        values: Some(v),
    }
}

/// The skycar's names.
fn names() -> Values {
    let repo = repo();
    Values::read(&Kit::load(&repo).unwrap(), &repo).unwrap().0
}

fn made() -> Made {
    let mut t = Tower::default();
    let mut rng = Lcg(SEED);
    build_gate_segments(&mut t, &mut rng).unwrap();
    build_park(&mut t, &mut rng).unwrap();
    let place = unturned();
    let gate = park_gate(Switch::On).unwrap().unwrap();
    let park = park(&t, &place, &values()).unwrap();
    let finish_of = |m: Mat| finish(m, place.tower);
    let id = garden(&place);
    let element_of = |_: &PieceTag| -> ElementId { id };
    let lowered = lower(
        &t,
        &t.prims,
        &place,
        &finish_of,
        &element_of,
        &park.replaced,
        coplanar_values(),
    )
    .unwrap();
    let gated = gated(&park_boxes(&t), &gate);
    let mut rows: Vec<GameRow> = lowered
        .rows
        .into_values()
        .flatten()
        .map(|part| GameRow {
            part,
            flags: WALK_FLAGS,
            name: None,
        })
        .collect();
    gate_split(&mut rows, &gated, &place, &gate, coplanar_values().set).unwrap();
    let v = names();
    let fixed: Vec<&PartRow> = rows
        .iter()
        .chain(park.out.rows.values().flatten())
        .map(|r| &r.part)
        .collect();
    let bay = bays(&bay_inputs(&t, &place, &fixed, &v)).unwrap();
    Made {
        t,
        park,
        gated,
        lowered: rows,
        bay,
    }
}

/// The ledge, the gated park and the bay.
struct Site {
    grid: Grid,
    t: Tower,
    park: ParkOut,
    bay: BaysOut,
    deck: f64,
}

fn site_grid() -> Site {
    let m = made();
    let t = &m.t;
    let boxes = park_boxes(t);
    let deck = PY + table().unwrap().k.rise;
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
    let garden_rows = &m.park.out.rows[&garden(&unturned())];
    let bay_rows: Vec<&GameRow> = m.bay.out.rows.values().flatten().filter(|r| r.flags.collide).collect();
    // Floors, lowest first: the slab, the park's surfaces and treads, the bay's paving and gate stone.
    let mut floors: Vec<(Solid, bool)> = vec![(ledge.into_iter().next().unwrap(), true)];
    for b in &boxes {
        if WALK_SITES.contains(&b.site()) || PLANTED.contains(&b.site()) {
            floors.push((of_box(b), WALK_SITES.contains(&b.site())));
        }
    }
    floors.extend(
        garden_rows
            .iter()
            .filter(|r| r.part.tag.site == site::STAIRS)
            .map(|r| (of_row(r), true)),
    );
    let is_floor = |s: &Solid| (s.y[1] - deck).abs() < CLOSE;
    floors.extend(bay_rows.iter().map(|r| of_row(r)).filter(is_floor).map(|s| (s, true)));
    for (s, walk) in &floors {
        for k in grid.points(s) {
            if grid.level[k].is_none_or(|l| s.y[1] > l + CLOSE) {
                grid.level[k] = Some(s.y[1]);
                grid.walk[k] = *walk;
            }
        }
    }
    // Obstacles: the park's other pieces (not those the game replaces, nor the gated guard's, which stand as their
    // parted runs), the guards' ends and the gated runs, the bay's other colliding rows, SKY GATE's other pieces.
    let mut solids: Vec<Solid> = boxes
        .iter()
        .filter(|b| {
            let s = b.site();
            !WALK_SITES.contains(&s)
                && !PLANTED.contains(&s)
                && s != site::CORE_GLASS
                && !m.park.replaced.contains(&b.tag)
                && !m.gated.contains(&b.tag)
        })
        .map(of_box)
        .collect();
    solids.extend(
        garden_rows
            .iter()
            .filter(|r| r.part.tag.site == site::GUARDS)
            .map(of_row),
    );
    solids.extend(m.lowered.iter().filter(|r| m.gated.contains(&r.part.tag)).map(of_row));
    solids.extend(bay_rows.iter().map(|r| of_row(r)).filter(|s| !is_floor(s)));
    // SKY GATE's other boxes and prisms near the ledge (its legs among them) and the lobby's colliding rows, as
    // `game_park_walk` has them.
    for b in study_boxes(t).iter().filter(|b| b.tag.builder != Builder::Park) {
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
    let lobby = &m.park.out.rows[&lobby_element(&unturned())];
    solids.extend(lobby.iter().filter(|r| r.flags.collide).map(of_row));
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
    for s in &solids {
        for k in grid.points(&grown(s)) {
            if let Some(l) = grid.level[k]
                && s.y[0] < l + riser() - CLOSE
                && s.y[1] > l + riser() + CLOSE
            {
                grid.blocked[k] = true;
            }
        }
    }
    Site {
        grid,
        t: m.t,
        park: m.park,
        bay: m.bay,
        deck,
    }
}

/// A box solid grown half a grid step every way in plan, so a gap the grid's step can't resolve (narrower than it, as
/// the 0.3 between the park's guard and each deck side guard is, where no player fits) is closed; a prism is as it is.
fn grown(s: &Solid) -> Solid {
    let foot = match &s.foot {
        Foot::Rect(lo, hi) => Foot::Rect(lo.map(|v| v - G / 2.0), hi.map(|v| v + G / 2.0)),
        Foot::Poly(p) => Foot::Poly(p.clone()),
    };
    Solid { foot, y: s.y }
}

/// The flood from the lobby's hall.
fn reached(s: &Site) -> Vec<bool> {
    let g = &s.grid;
    let ok = |k: usize| g.walk[k] && !g.blocked[k];
    let stop = s.park.stop.as_ref().unwrap();
    let start = g.index([stop.teleport.x, -stop.teleport.y]).unwrap();
    let mut seen = vec![false; g.level.len()];
    let mut queue = VecDeque::from([start]);
    seen[start] = true;
    while let Some(k) = queue.pop_front() {
        for n in g.neighbours(k).flatten() {
            let step = (g.level[n].unwrap_or(f64::INFINITY) - g.level[k].unwrap_or(0.0)).abs();
            if !seen[n] && ok(n) && step <= riser() + CLOSE {
                seen[n] = true;
                queue.push_back(n);
            }
        }
    }
    seen
}

/// The element of one of the Sky Garden page's groups.
fn group_element(name: &str) -> ElementId {
    let t = table().unwrap();
    let mut groups: Vec<&str> = Vec::new();
    for p in &t.sky_garden.parts {
        if !groups.contains(&p.group.as_str()) {
            groups.push(&p.group);
        }
    }
    element(Bay::SkyGarden, groups.iter().position(|g| *g == name).unwrap()).unwrap()
}

#[test]
fn the_deck_is_reached_through_the_gate_and_every_reached_edge_is_guarded() {
    let s = site_grid();
    let seen = reached(&s);
    let g = &s.grid;
    let k = table().unwrap().k.clone();
    // The deck, mid way between the gate's posts and the deck's far edge.
    let opt = &table().unwrap().sky_garden.opt;
    let mid = [(k.gate[0] + k.gate[1]) / 2.0, (opt.pads[0][1] + opt.z1) / 2.0];
    let at = g.index(mid).unwrap();
    assert!(seen[at], "the deck at {mid:?} is not reached through the gate");
    assert!(
        (g.level[at].unwrap() - s.deck).abs() < CLOSE,
        "the deck's walk is at its top"
    );
    let (mut worst, mut where_): (f64, [f64; 2]) = (0.0, [0.0; 2]);
    for k in (0..seen.len()).filter(|&k| seen[k]) {
        let l = g.level[k].unwrap();
        for n in g.neighbours(k).filter(|n| n.is_none_or(|n| !g.blocked[n])) {
            let below = n.and_then(|n| g.level[n]).map(|m| l - m);
            assert!(
                below.is_some(),
                "a reached point at {:?} beside no floor",
                g.at(k % g.nx, k / g.nx)
            );
            if below.is_some_and(|b| b > worst) {
                (worst, where_) = (below.unwrap_or(0.0), g.at(k % g.nx, k / g.nx));
            }
        }
    }
    assert!(
        worst < 2.0 * riser(),
        "a drop of {worst} beside a reached walk at {where_:?}"
    );
    // The deck's guards' rails over the deck.
    let guards = &s.bay.out.rows[&group_element(group::GUARD)];
    let top = guards.iter().map(|r| of_row(r).y[1]).fold(f64::NEG_INFINITY, f64::max);
    let lowest_rail = guards
        .iter()
        .map(of_row)
        .filter(|s| (s.y[1] - top).abs() < CLOSE)
        .map(|s| s.y[1])
        .fold(f64::INFINITY, f64::min);
    assert!(
        lowest_rail - s.deck >= balustrade_h() - CLOSE,
        "the deck's rail {} over it",
        lowest_rail - s.deck
    );
    println!(
        "largest drop beside a reached walk {worst:.3}; the deck's rail {:.2} over it",
        lowest_rail - s.deck
    );
}

#[test]
fn the_walk_through_the_gate_has_no_step() {
    let s = site_grid();
    let g = &s.grid;
    let k = table().unwrap().k.clone();
    let x = (k.gate[0] + k.gate[1]) / 2.0;
    // From the observation deck's oak (the park's deck box under the gate's middle) to the bay's deck past the gate.
    let oak = park_boxes(&s.t)
        .into_iter()
        .filter(|b| b.site() == site::DECK && b.lo[0] < x && b.hi[0] > x)
        .map(|b| b.hi[2])
        .fold(f64::NEG_INFINITY, f64::max);
    let z1 = table().unwrap().sky_garden.opt.pads[0][1];
    let mut z = oak - 2.0 * G;
    let mut points = 0;
    while z <= z1 {
        let at = g.index([x, z]).unwrap();
        let l = g.level[at].unwrap();
        assert!(
            (l - s.deck).abs() < CLOSE,
            "the walk through the gate at z {z:.2} stands {:.3} off the deck's height",
            l - s.deck
        );
        z += G;
        points += 1;
    }
    println!("{points} points level from the oak's edge at z {oak:.2} to z {z1:.2}");
}

#[test]
fn the_gate_and_the_gated_guards_runs_share_no_plane_across_looks() {
    let m = made();
    let place = unturned();
    let id = garden(&place);
    let mut parts: Vec<PartRow> = m.park.out.rows[&id]
        .iter()
        .filter(|r| r.part.tag.site == site::GUARDS)
        .map(|r| r.part.clone())
        .collect();
    parts.extend(
        m.lowered
            .iter()
            .filter(|r| m.gated.contains(&r.part.tag) || r.part.tag.site == site::DECK)
            .map(|r| r.part.clone()),
    );
    let gate_id = group_element(group::GATE);
    let gate_rows: Vec<PartRow> = m.bay.out.rows[&gate_id].iter().map(|r| r.part.clone()).collect();
    let v = names();
    let bay_seats = seats(&bay_inputs(&m.t, &place, &[], &v)).unwrap();
    let seated: BTreeMap<ElementId, _> = bay_seats.into_iter().filter(|(e, _)| *e == gate_id).collect();
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = CheckValues::load(&kit).unwrap().coplanar_tol;
    let rows = [(id, &parts[..]), (gate_id, &gate_rows[..])];
    let out = coplanar_seated(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH, &seated).unwrap();
    assert!(out.iter().all(|o| o.passed), "{out:?}");
    println!(
        "{} parts: the gated runs, the closers and the observation deck; {} the gate's",
        parts.len(),
        gate_rows.len()
    );
}
