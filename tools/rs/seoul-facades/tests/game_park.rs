//! L5's park rows (`game::park`) on the study's park (`study::park::build_park` into an empty sink): the benches'
//! Seats lie on their boards, a pitch each, facing the garden plan's way; each of the 15 bollards and 4 uplights hangs
//! on a carrier row of its element, inside or on its study lamp; each flight gets its treads on its high half, every
//! step at most a riser; the lobby (the SkyFloor stop's element, its LiftLobby model's rows after the shell's) lies
//! inside the core block, its shell's outside is the block's, and it replaces the block; on the turned tower the stop
//! is on a local x wall, turned square so its hall opens straight at the glass front, its back on the shell's back wall
//! and centred across it, the hall lies inside the shell and its mouth has
//! Plan.CLEAR_AISLE of clear floor before the shell, the door aside; the stop's fields are
//! `lifts_row`'s; the park's walk surfaces and guards collide and its water and glass front don't; the forecourts' 10
//! bollards are lowered as drawn, a post and a `line` cap each, with no light or carrier.
//!
//! Run: `cargo test -p seoul-facades --test game_park` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use geom::frame::{RowAngles, row_rotation};
use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::elements::Floor;
use seoul_facades::game::park::REBUILT_SITES;
use seoul_facades::game::park::lobby::names::name::ZONE;
use seoul_facades::game::park::{
    ParkBox, WALK_FLAGS, garden, lobby_element, park, park_boxes,
    seats::SEAT_FINISH,
    stairs::{CHEEK_FINISH, TREAD_FINISH},
    study_flags,
};
use seoul_facades::game::{GameOut, GameRow};
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, Placement, lower};
use seoul_facades::names::{Builder, ElementId, Helper, Mat};
use seoul_facades::study::park::{build_park, site};
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::{PieceTag, Tower};
use support::{clear_aisle, clear_primary, placed, riser, unturned, values};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// Any seed: the park draws nothing.
const SEED: u32 = 1;
/// Lengths in the study's coordinates computed two ways agree this closely.
const CLOSE: f64 = 1e-6;
/// The plan's lights: 15 bollards and 4 uplights (section 6 item 7).
const BOLLARDS: usize = 15;
const UPLIGHTS: usize = 4;
/// The forecourts' bollards (html line 1176): five each side, each a post and a `line` cap.
const FORECOURT_BOLLARDS: usize = 10;
/// The study's forecourt bollard cap (html line 1176): 0.9 by 0.6 high by 0.9.
const CAP: [f64; 3] = [0.9, 0.6, 0.9];
/// A part's corners: each axis's half size either way.
const SIGNS: [f64; 2] = [-0.5, 0.5];

fn park_sink() -> Tower {
    let mut t = Tower::default();
    build_park(&mut t, &mut Lcg(SEED)).unwrap();
    t
}

/// A row's extent in the study's frame under [`unturned`] (plan (x, y, z) is study (x, -z, y)): its plan box, each
/// axis's half the sizes' reach along it.
fn extent(row: &GameRow) -> ([f64; 3], [f64; 3]) {
    let [yaw, pitch, roll] = row.part.angles;
    let r = row_rotation(RowAngles { yaw, pitch, roll });
    let s = row.part.size;
    let axes = [r.column(0) * s.x, r.column(1) * s.y, r.column(2) * s.z];
    let half = |k: usize| axes.iter().map(|a| [a.x, a.y, a.z][k].abs()).sum::<f64>() / 2.0;
    let c = row.part.centre;
    let (hx, hy, hz) = (half(0), half(1), half(2));
    ([c.x - hx, c.z - hz, -c.y - hy], [c.x + hx, c.z + hz, -c.y + hy])
}

fn inside(lo: [f64; 3], hi: [f64; 3], b: &ParkBox) -> bool {
    (0..3).all(|k| lo[k] >= b.lo[k] - CLOSE && hi[k] <= b.hi[k] + CLOSE)
}

fn rows(out: &GameOut, place: &Placement) -> Vec<GameRow> {
    out.rows[&garden(place)].clone()
}

#[test]
fn every_bench_board_carries_a_seat_per_pitch_facing_the_plans_way() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let p = park(&t, &unturned(), &values()).unwrap();
    let seats: Vec<GameRow> = rows(&p.out, &unturned()).into_iter().filter(|r| r.flags.seat).collect();
    let boards: Vec<&ParkBox> = boxes
        .iter()
        .filter(|b| b.site() == site::BENCHES && b.mat == Mat::Oak)
        .collect();
    let mut want = 0;
    for b in &boards {
        let len = (b.hi[0] - b.lo[0]).max(b.hi[2] - b.lo[2]);
        let n = (len / values().seat_pitch).floor() as usize;
        let on: Vec<&GameRow> = seats
            .iter()
            .filter(|s| {
                let (lo, hi) = extent(s);
                let (blo, bhi) = (b.lo, b.hi);
                (0..3)
                    .filter(|&k| k != 1)
                    .all(|k| lo[k] >= blo[k] - CLOSE && hi[k] <= bhi[k] + CLOSE)
                    && (hi[1] - b.top()).abs() < CLOSE
            })
            .collect();
        assert_eq!(on.len(), n, "bench {:?}", b.tag);
        // The look vector (local v, Roblox's -Z): a board long along study x faces study +z (plan -y), one long along
        // z faces +x.
        for s in on {
            let [yaw, pitch, roll] = s.part.angles;
            let look = row_rotation(RowAngles { yaw, pitch, roll }).column(1);
            let along_x = b.hi[0] - b.lo[0] >= b.hi[2] - b.lo[2];
            let want_look = if along_x {
                Vec3::new(0.0, -1.0, 0.0)
            } else {
                Vec3::new(1.0, 0.0, 0.0)
            };
            assert!((look - want_look).length() < 1e-6, "seat on {:?} looks {look:?}", b.tag);
            assert_eq!(s.part.finish.to_string(), SEAT_FINISH);
        }
        want += n;
    }
    assert_eq!(seats.len(), want);
    println!("park seats: {} on {} benches", seats.len(), boards.len());
}

#[test]
fn each_light_hangs_on_a_carrier_at_its_lamp() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let p = park(&t, &unturned(), &values()).unwrap();
    let rows = rows(&p.out, &unturned());
    let lights = &p.out.lights[&garden(&unturned())];
    let mut count = std::collections::BTreeMap::new();
    for l in lights {
        let row = &rows[l.part];
        assert!(!row.flags.collide && !row.flags.seat);
        assert!((row.part.centre - l.at).length() < CLOSE);
        let (lo, hi) = extent(row);
        let lamp_site = if l.class.ends_with("GardenBollard") {
            site::BOLLARDS
        } else {
            site::UPLIGHTS
        };
        let lamp = boxes
            .iter()
            .filter(|b| b.site() == lamp_site && b.mat == Mat::Line)
            .find(|b| {
                let on_top = (lo[1] - b.top()).abs() < CLOSE;
                let xz = [0, 2]
                    .iter()
                    .all(|&k| lo[k] >= b.lo[k] - CLOSE && hi[k] <= b.hi[k] + CLOSE);
                xz && (inside(lo, hi, b) || on_top)
            });
        assert!(lamp.is_some(), "{} at {:?} on no lamp", l.class, l.at);
        *count.entry(l.class.clone()).or_insert(0) += 1;
    }
    assert_eq!(count.get("kit:GardenBollard"), Some(&BOLLARDS));
    assert_eq!(count.get("kit:GardenUplight"), Some(&UPLIGHTS));
    // On the turned tower the lights hang on the same rows.
    let turned = park(&t, &placed(), &values()).unwrap();
    for l in &turned.out.lights[&garden(&placed())] {
        let row = &turned.out.rows[&garden(&placed())][l.part];
        assert!((row.part.centre - l.at).length() < CLOSE);
    }
}

#[test]
fn each_flight_gets_its_upper_steps_on_its_high_half() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let p = park(&t, &unturned(), &values()).unwrap();
    let treads: Vec<GameRow> = rows(&p.out, &unturned())
        .into_iter()
        .filter(|r| r.part.tag.site == site::STAIRS && r.part.finish.to_string() == TREAD_FINISH)
        .collect();
    let flights: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::STAIRS).collect();
    for f in &flights {
        let on: Vec<&GameRow> = treads
            .iter()
            .filter(|r| {
                let (lo, hi) = extent(r);
                [0, 2]
                    .iter()
                    .all(|&k| lo[k] >= f.lo[k] - CLOSE && hi[k] <= f.hi[k] + CLOSE)
            })
            .collect();
        assert!(!on.is_empty(), "flight {:?} has no tread", f.tag);
        let mut tops: Vec<f64> = on.iter().map(|r| extent(r).1[1]).collect();
        tops.sort_by(f64::total_cmp);
        let mut last = f.top();
        for top in tops {
            assert!(top - last <= riser() + CLOSE, "flight {:?} steps {}", f.tag, top - last);
            last = top;
        }
        for r in on {
            assert!((extent(r).0[1] - f.top()).abs() < CLOSE, "a tread off its flight");
            assert_eq!(r.flags, WALK_FLAGS);
        }
    }
    println!("park treads: {} on {} flights", treads.len(), flights.len());
}

#[test]
fn each_flight_gets_a_cheek_each_side_stepped_with_it() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let p = park(&t, &unturned(), &values()).unwrap();
    let cheeks: Vec<GameRow> = rows(&p.out, &unturned())
        .into_iter()
        .filter(|r| r.part.tag.site == site::STAIRS && r.part.finish.to_string() == CHEEK_FINISH)
        .collect();
    for f in boxes.iter().filter(|b| b.site() == site::STAIRS) {
        // Beside the flight: touching one of its sides, within its run, from its foot, no higher than a riser over it.
        let beside: Vec<&GameRow> = cheeks
            .iter()
            .filter(|r| {
                let (lo, hi) = extent(r);
                let touches = [0, 2]
                    .iter()
                    .any(|&k| (hi[k] - f.lo[k]).abs() < CLOSE || (lo[k] - f.hi[k]).abs() < CLOSE);
                touches && (lo[1] - f.lo[1]).abs() < CLOSE && hi[1] <= f.top() + 2.0 * riser()
            })
            .collect();
        assert!(beside.len() >= 2, "flight {:?} has {} cheeks", f.tag, beside.len());
    }
    println!("park cheeks: {}", cheeks.len());
}

#[test]
fn the_lobby_fills_the_core_block_it_replaces() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let core = boxes
        .iter()
        .find(|b| b.site() == site::CORE && b.mat == Mat::Stone)
        .unwrap();
    let p = park(&t, &unturned(), &values()).unwrap();
    // The core block first, then the pieces the game builds properly.
    assert_eq!(p.replaced[0], core.tag);
    assert!(p.replaced[1..].iter().all(|r| REBUILT_SITES.contains(&r.site)));
    // The lobby is the SkyFloor stop's element; its LiftLobby model's rows follow the shell's and hold the zone.
    let id = lobby_element(&unturned());
    assert_eq!(id, Floor::SkyFloor.slot(TowerKey::SkyGate).id().unwrap());
    let lobby = &p.out.rows[&id];
    let from = p.lobby_model.unwrap();
    assert!(from > 0 && from < lobby.len(), "the shell's rows, then the model's");
    assert!(
        lobby[..from].iter().all(|r| r.name.is_none()),
        "the shell's rows are unnamed"
    );
    assert_eq!(lobby.iter().filter(|r| r.name == Some(ZONE)).count(), 1);
    assert!(
        lobby[from..].iter().any(|r| r.name == Some(ZONE)),
        "the zone is the model's"
    );
    let mut lo = [f64::INFINITY; 3];
    let mut hi = [f64::NEG_INFINITY; 3];
    for r in lobby {
        let (a, b) = extent(r);
        // Every lobby part lies in the block, the lift wall, sills and shafts reaching a car slab under the floor
        // into the ledge (`lift_lobby`'s z_base).
        let mut below = a;
        below[1] += values().lobby.car_slab;
        assert!(inside(below, b, core), "{:?} outside the core", r.name);
        for k in 0..3 {
            lo[k] = lo[k].min(a[k]);
            hi[k] = hi[k].max(b[k]);
        }
    }
    for k in [0, 2] {
        assert!(
            (lo[k] - core.lo[k]).abs() < CLOSE && (hi[k] - core.hi[k]).abs() < CLOSE,
            "axis {k}"
        );
    }
    assert!((hi[1] - core.top()).abs() < CLOSE);
    let stop = p.stop.unwrap();
    assert!((stop.z - core.lo[1]).abs() < CLOSE);
    assert_eq!(stop.doors, values().lobby.lifts);
    assert!(stop.on_plan_x_wall(), "unturned, the core's front faces plan x");
    let lights = &p.out.lights[&lobby_element(&unturned())];
    assert_eq!(lights.len(), values().lobby.lifts);
    println!("park lobby rows: {}", lobby.len());
}

/// The lobby's rows lying wholly in the study's floor (the doors' sills) end a set (`Kit.Detail.COPLANAR_SET`) under
/// its top, the core block's foot (brief 64 item 28, the director's ruling 4). Catches a sill back in the floor's top.
#[test]
fn the_lobbys_sills_end_a_set_under_the_floor() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let core = boxes
        .iter()
        .find(|b| b.site() == site::CORE && b.mat == Mat::Stone)
        .unwrap();
    let p = park(&t, &unturned(), &values()).unwrap();
    let floor = core.lo[1];
    let lobby = &p.out.rows[&lobby_element(&unturned())][p.lobby_model.unwrap()..];
    let under: Vec<f64> = lobby
        .iter()
        .map(|r| r.part.centre.z + r.part.size.z / 2.0)
        .filter(|top| *top < floor + CLOSE)
        .collect();
    assert_eq!(under.len(), values().lobby.lifts, "a sill per door");
    for top in under {
        assert!(
            (top - (floor - values().lobby.set)).abs() < CLOSE,
            "a sill's top at {top}"
        );
    }
}

#[test]
fn walks_and_guards_collide_and_the_water_and_glass_front_dont() {
    let tag = |builder, site| PieceTag {
        builder,
        helper: Helper::Inline,
        site,
        call: 0,
    };
    for s in [
        site::PAVING,
        site::DECK,
        site::STONES,
        site::STAIRS,
        site::LANDING,
        site::GUARDS,
    ] {
        assert_eq!(study_flags(&tag(Builder::Park, s)), Some(WALK_FLAGS));
    }
    for s in [site::WATER, site::CORE_GLASS] {
        assert!(!study_flags(&tag(Builder::Park, s)).unwrap().collide);
    }
    assert_eq!(study_flags(&tag(Builder::Park, site::PINE_TRUNKS)), None);
    assert_eq!(study_flags(&tag(Builder::Gate, site::PAVING)), None);
}

/// A plan point as the study's (x, z) under `place` (the placement's turn is its own inverse).
fn study_xz(place: &Placement, p: Vec3) -> Vec2 {
    let (sn, c) = place.yaw_deg.to_radians().sin_cos();
    let (x, y) = (p.x - place.centre[0], p.y - place.centre[1]);
    Vec2::new(x * c + y * sn, x * sn - y * c)
}

/// A row's eight corners in plan space.
fn corners(row: &GameRow) -> Vec<Vec3> {
    let [yaw, pitch, roll] = row.part.angles;
    let r = row_rotation(RowAngles { yaw, pitch, roll });
    let s = row.part.size;
    let mut out = Vec::new();
    for a in SIGNS {
        for b in SIGNS {
            for c in SIGNS {
                out.push(row.part.centre + r.column(0) * (a * s.x) + r.column(1) * (b * s.y) + r.column(2) * (c * s.z));
            }
        }
    }
    out
}

/// The clear depth before the hall's mouth `a` to `b` (study x, z) along `dir`, inside the shell's inside `lo` to `hi`:
/// the least run to a wall over the mouth, a run out through the door (`door` on the front at `hi.x`) not counted. The
/// run is linear between the points whose ray meets a corner or a door jamb, so those and the mouth's ends decide it.
fn clear_depth(a: Vec2, b: Vec2, dir: Vec2, lo: Vec2, hi: Vec2, door: [f64; 2]) -> f64 {
    let run = |p: Vec2| -> f64 {
        let mut best = (f64::INFINITY, false);
        for (wall, at, along_x) in [
            (lo.x, false, true),
            (hi.x, true, true),
            (lo.y, false, false),
            (hi.y, false, false),
        ] {
            let (pc, dc) = if along_x { (p.x, dir.x) } else { (p.y, dir.y) };
            if dc.abs() < CLOSE {
                continue;
            }
            let t = (wall - pc) / dc;
            if t > -CLOSE && t < best.0 {
                let z = p.y + dir.y * t;
                best = (t, at && z > door[0] && z < door[1]);
            }
        }
        if best.1 { f64::INFINITY } else { best.0 }
    };
    let mut points = vec![a, b];
    let targets = [
        Vec2::new(lo.x, lo.y),
        Vec2::new(lo.x, hi.y),
        Vec2::new(hi.x, lo.y),
        Vec2::new(hi.x, hi.y),
        Vec2::new(hi.x, door[0]),
        Vec2::new(hi.x, door[1]),
    ];
    let e = b - a;
    for q in targets {
        // a + s e + t dir = q.
        let det = e.x * (-dir.y) - e.y * (-dir.x);
        if det.abs() < CLOSE {
            continue;
        }
        let r = q - a;
        let s = (r.x * (-dir.y) - r.y * (-dir.x)) / det;
        if (0.0..=1.0).contains(&s) {
            points.push(a + e * s);
        }
    }
    points.into_iter().map(run).fold(f64::INFINITY, f64::min)
}

#[test]
fn the_turned_lobby_stands_square_in_the_shell_facing_its_glass() {
    let t = park_sink();
    let boxes = park_boxes(&t);
    let block = |s: u32, m: Mat| *boxes.iter().find(|b| b.site() == s && b.mat == m).unwrap();
    let (core, glass) = (block(site::CORE, Mat::Stone), block(site::CORE_GLASS, Mat::GlassBox));
    let v = values().lobby;
    let place = placed();
    let p = park(&t, &place, &values()).unwrap();
    let stop = p.stop.unwrap();
    // LiftTowerRows' rule, in the lobby's local frame: inward exactly +1 or -1 along x, the call panel and directory on
    // the wall's x.
    assert!(stop.on_plan_x_wall());
    assert_eq!(stop.inward.y, 0.0);
    assert_eq!(stop.inward.x.abs(), 1.0);
    assert_eq!(stop.along, Vec3::Y);
    for q in [stop.door1, stop.call_panel, stop.directory] {
        assert_eq!(q.x, stop.face.x);
    }
    // Turned by the tower's yaw reduced to a quarter turn, the hall opens straight at the glass front (the study's +x).
    let off = (stop.turn.deg - place.yaw_deg).rem_euclid(90.0);
    assert!(off < CLOSE || 90.0 - off < CLOSE, "turn {}", stop.turn.deg);
    let opens = stop.world(stop.face + stop.inward) - stop.world(stop.face);
    let study = study_xz(&place, place.point([0.0; 3]) + opens) - study_xz(&place, place.point([0.0; 3]));
    assert!(
        (study - Vec2::new(1.0, 0.0)).length() < CLOSE,
        "the hall opens along {study:?}"
    );
    // The study's front is the core's +x face.
    assert!(glass.centre()[0] > core.hi[0] - (core.hi[0] - core.lo[0]) / 2.0);
    let cw = v.core_wall;
    let (lo, hi) = (
        Vec2::new(core.lo[0] + cw, core.lo[2] + cw),
        Vec2::new(core.hi[0] - cw, core.hi[2] - cw),
    );
    for r in &p.out.rows[&lobby_element(&place)] {
        for c in corners(r) {
            let q = study_xz(&place, c);
            // The shell (no name) fills the block; the model (named) stands inside the shell, reaching a car slab
            // under the floor into the ledge.
            let (a, b) = if r.name.is_some() {
                (lo, hi)
            } else {
                (Vec2::new(core.lo[0], core.lo[2]), Vec2::new(core.hi[0], core.hi[2]))
            };
            let inside = q.x >= a.x - CLOSE && q.x <= b.x + CLOSE && q.y >= a.y - CLOSE && q.y <= b.y + CLOSE;
            assert!(inside, "{:?} at {q:?} outside", r.name);
            assert!(
                c.z >= core.lo[1] - v.car_slab - CLOSE && c.z <= core.top() + CLOSE,
                "{:?}",
                r.name
            );
        }
    }
    // Every part of the model square to the tower: each axis plumb, or level at the tower's yaw plus a whole number of
    // quarter turns.
    for r in p.out.rows[&lobby_element(&place)].iter().filter(|r| r.name.is_some()) {
        let [yaw, pitch, roll] = r.part.angles;
        let m = row_rotation(RowAngles { yaw, pitch, roll });
        for k in 0..3 {
            let a = m.column(k);
            let off = (a.y.atan2(a.x).to_degrees() - place.yaw_deg).rem_euclid(90.0);
            let square = (a.z.abs() - 1.0).abs() < CLOSE || (a.z.abs() < CLOSE && (off < CLOSE || 90.0 - off < CLOSE));
            assert!(
                square,
                "{:?} at angles {:?} isn't square to the tower",
                r.name, r.part.angles
            );
        }
    }
    // Square in the shell: the model's back on the shell's back wall, centred across it.
    let named: Vec<Vec2> = p.out.rows[&lobby_element(&place)]
        .iter()
        .filter(|r| r.name.is_some())
        .flat_map(corners)
        .map(|c| study_xz(&place, c))
        .collect();
    let back = named.iter().map(|q| q.x).fold(f64::INFINITY, f64::min);
    let across = named
        .iter()
        .map(|q| q.y)
        .fold([f64::INFINITY, f64::NEG_INFINITY], |s, y| [s[0].min(y), s[1].max(y)]);
    // The pivot's snap to the output lattice moves the lobby by at most half a thousandth.
    let snap = 5e-4;
    assert!(
        (back - lo.x).abs() < snap,
        "the back at {back}, the shell's inside at {}",
        lo.x
    );
    assert!(
        ((across[0] + across[1]) - (lo.y + hi.y)).abs() / 2.0 < snap,
        "{across:?} across {lo:?} to {hi:?}"
    );
    // The hall's mouth: `um` past the wall's face, the hall's width about the face's point.
    let hall_d = v.front_clear + v.core_wall;
    let bank = (v.lifts as f64 - 1.0) * v.lift_pitch + v.lift_size;
    let half = (bank + v.lift_pitch - v.lift_door) / 2.0;
    let mouth = stop.face + stop.inward * hall_d;
    let (a, b) = (
        study_xz(&place, stop.world(mouth - stop.along * half)),
        study_xz(&place, stop.world(mouth + stop.along * half)),
    );
    let dir = study;
    let depth = clear_depth(a, b, dir, lo, hi, [glass.lo[2], glass.hi[2]]);
    println!(
        "park lobby clear depth before the mouth: {depth} (Plan.CLEAR_AISLE {}, Plan.CLEAR_PRIMARY {})",
        clear_aisle(),
        clear_primary()
    );
    assert!(depth >= clear_aisle() - CLOSE, "{depth}");
}

#[test]
fn the_forecourt_bollards_lower_as_drawn_with_no_light() {
    let t = park_sink();
    let place = placed();
    let p = park(&t, &place, &values()).unwrap();
    let finish_of = |m: Mat| finish(m, place.tower);
    let element = |_: &PieceTag| -> ElementId { garden(&place) };
    let lowered = lower(&t, &t.prims, &place, &finish_of, &element, &p.replaced, coplanar()).unwrap();
    let rows: Vec<_> = lowered
        .rows
        .values()
        .flatten()
        .filter(|r| r.tag.builder == Builder::Park && r.tag.site == site::FORECOURT_BOLLARDS)
        .collect();
    assert_eq!(rows.len(), 2 * FORECOURT_BOLLARDS, "a post and a cap each, none merged");
    let caps: Vec<_> = rows
        .iter()
        .filter(|r| r.finish == finish(Mat::Line, place.tower))
        .collect();
    assert_eq!(caps.len(), FORECOURT_BOLLARDS);
    for c in &caps {
        // The row's x and y sizes are the study's x and z, its z the study's height.
        let s = [c.size.x, c.size.z, c.size.y];
        assert!((0..3).all(|k| (s[k] - CAP[k]).abs() < CLOSE), "cap {:?}", c.size);
    }
    // The park replaces none of them and hangs no light on them.
    assert!(p.replaced.iter().all(|r| r.site != site::FORECOURT_BOLLARDS));
    let lights = &p.out.lights[&garden(&place)];
    assert_eq!(lights.len(), BOLLARDS + UPLIGHTS);
    let garden_rows = &p.out.rows[&garden(&place)];
    assert!(garden_rows.iter().all(|r| r.part.tag.site != site::FORECOURT_BOLLARDS));
    for l in lights {
        let lamp = garden_rows[l.part].part.tag.site;
        assert!(lamp == site::BOLLARDS || lamp == site::UPLIGHTS);
    }
    println!("forecourt bollards lowered: {} rows, {} caps", rows.len(), caps.len());
}

#[test]
fn the_run_reads_the_park_values_from_their_homes() {
    let (got, _) = seoul_facades::run::park::values(support::kit()).unwrap();
    assert_eq!(
        got,
        values(),
        "Kit's and Plan's values, and the Python constants run::park names"
    );
}
