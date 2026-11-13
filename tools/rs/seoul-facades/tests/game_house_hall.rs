//! GUST's ground hall after its bank retires (brief 66 step 4; `docs/detail-notes/66/move-plan.md` sections 4 F4 and
//! 7): GUST has no lift rows, no `LiftLobby` and no sky stop, its junction storey stays reserved; its core shell stands
//! round the house elevator hall's box (`game::ground::house_hall::HALL`), open at the core door, its landing and box
//! reserved as the `Lobby` stop's volumes, the walks ending at the landing and the door. NEEDLE's and SKY GATE's banks
//! keep their ground rows. The study frame is checked against the frame gust-lobby's plan writes
//! (`docs/detail-notes/64/fitout/gust-lobby/plan.md` section 2), worked here. Run with
//! `cargo test -p seoul-facades --test game_house_hall`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::GameRow;
use seoul_facades::game::ground::check::corners;
use seoul_facades::game::ground::house_hall::{HALL, at};
use seoul_facades::game::ground::{
    Ground, JUNCTION, LOBBY, M_CORE, M_LIFT, M_LOBBY, SKY_FLOOR, StopRole, StudyChange, WALK_CORE,
};
use seoul_facades::game::junction::Switch;
use seoul_facades::lower::Placement;

use ground_support::{ground, ground_switched, towers};

/// Points closer than this are one.
const NEAR: f64 = 1e-6;
/// The output lattice's step: an outline's points are snapped to it.
const STEP: f64 = 1e-3;
/// A sample's step across a face or an opening, studs.
const SAMPLE: f64 = 0.5;
/// Half: a middle.
const HALF: f64 = 2.0;

/// The study point (x, z) in plan by gust-lobby's plan's frame: the tower's centre plus (x cos t + z sin t,
/// x sin t - z cos t), t the tower's yaw.
fn frame(place: &Placement, p: [f64; 2]) -> Vec2 {
    let (s, c) = place.yaw_deg.to_radians().sin_cos();
    Vec2::new(
        place.centre[0] + p[0] * c + p[1] * s,
        place.centre[1] + p[0] * s - p[1] * c,
    )
}

/// The middle of a span.
fn mid(s: [f64; 2]) -> f64 {
    (s[0] + s[1]) / HALF
}

/// Whether the convex counter-clockwise or clockwise `poly` holds `q` at least `inset` inside every edge.
fn within(poly: &[Vec2], q: Vec2, inset: f64) -> bool {
    let n = poly.len();
    let area: f64 = (0..n).map(|i| poly[i].cross(poly[(i + 1) % n])).sum();
    let sign = area.signum();
    (0..n).all(|i| {
        let (a, b) = (poly[i], poly[(i + 1) % n]);
        sign * (b - a).cross(q - a) / (b - a).length() >= inset
    })
}

/// Whether the upright part of `r` holds the point `p` (its plan footprint and its height span).
fn holds(r: &GameRow, p: Vec3) -> bool {
    let c = corners(&r.part);
    let foot = crate_hull(c.iter().map(|q| q.plan()).collect());
    let (lo, hi) = c.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), q| {
        (lo.min(q.z), hi.max(q.z))
    });
    p.z > lo && p.z < hi && within(&foot, p.plan(), NEAR)
}

/// The convex hull of plan points, counter-clockwise (the monotone chain).
fn crate_hull(mut pts: Vec<Vec2>) -> Vec<Vec2> {
    pts.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    let mut out: Vec<Vec2> = Vec::new();
    for pass in [false, true] {
        let start = out.len();
        let iter: Box<dyn Iterator<Item = &Vec2>> = if pass {
            Box::new(pts.iter().rev())
        } else {
            Box::new(pts.iter())
        };
        for &p in iter {
            while out.len() >= start + 2
                && (out[out.len() - 1] - out[out.len() - 2]).cross(p - out[out.len() - 2]) <= 0.0
            {
                out.pop();
            }
            out.push(p);
        }
        out.pop();
    }
    out
}

/// GUST's core shell's rows: the one element in `Lobby.Core`.
fn shell(g: &Ground) -> &[GameRow] {
    let ids: Vec<_> = g
        .models
        .iter()
        .filter(|(_, p)| p.as_slice() == [M_LOBBY, M_CORE])
        .map(|(id, _)| *id)
        .collect();
    assert_eq!(ids.len(), 1, "GUST: one core shell");
    &g.out.rows[&ids[0]]
}

/// The hall's ceiling as the ground level gives it (the facts' `hall.ceilingZ`).
fn ceiling(g: &Ground) -> f64 {
    g.changes
        .iter()
        .find_map(|c| match c {
            StudyChange::HallFacts { ceiling, .. } => Some(*ceiling),
            _ => None,
        })
        .unwrap()
}

/// The shell's outer extent in the study frame: the box grown by a set and the house's core wall, each from its home.
fn outer() -> ([f64; 2], [f64; 2]) {
    let v = game_park_support::values().lobby;
    let d = v.set + v.core_wall;
    (
        [HALL.box_x[0] - d, HALL.box_x[1] + d],
        [HALL.box_z[0] - d, HALL.box_z[1] + d],
    )
}

#[test]
fn the_house_halls_numbers_are_in_the_towers_study_frame() {
    for (tower, (b, _)) in towers() {
        for p in [[0.0, 0.0], [7.0, -3.0], [-30.0, 6.0], [18.0, 24.0]] {
            let d = (at(&b.place, p) - frame(&b.place, p)).length();
            assert!(d < NEAR, "{tower:?} {p:?}: {d} from gust-lobby's frame");
        }
    }
}

/// GUST's bank is gone and its junction storey stays reserved under either switch of the move, each stated
/// (`layout_switched`): off, the junction prism is lowered hollow; on, the junction's glazing replaces it, none hollow.
#[test]
fn gust_has_no_bank_and_its_junction_stays_reserved() {
    for (switch, hollow) in [(Switch::Off, true), (Switch::On, false)] {
        let g = ground_switched(TowerKey::Gust, switch);
        let junction = g.stops.iter().filter(|s| s.floor == JUNCTION).count();
        assert_eq!(junction, 1, "GUST {switch:?}: the junction storey's volume");
        assert_eq!(
            g.changes.iter().any(|c| matches!(c, StudyChange::Hollow { .. })),
            hollow,
            "GUST {switch:?}: the junction prism lowered hollow"
        );
    }
    let g = ground(TowerKey::Gust);
    assert!(g.lifts.is_empty(), "GUST: lift rows");
    assert!(
        g.models
            .values()
            .all(|p| p.last() != Some(&M_LIFT) && p.first() != Some(&SKY_FLOOR)),
        "GUST: a LiftLobby or a sky stop's model"
    );
    assert!(
        g.stops.iter().all(|s| s.floor != SKY_FLOOR),
        "GUST: a sky stop's volume"
    );
    // NEEDLE's bank stops at its street lobby and its crown; SKY GATE's ground level gives its street lobby (its sky
    // stop is the park's, L5's).
    for (tower, stops) in [
        (TowerKey::Needle, &[LOBBY, SKY_FLOOR][..]),
        (TowerKey::SkyGate, &[LOBBY][..]),
    ] {
        let floors: Vec<&str> = ground(tower).lifts.iter().map(|r| r.floor).collect();
        for floor in stops {
            assert!(floors.contains(floor), "{tower:?}: no {floor} row");
        }
    }
}

/// The shell from the hall's floor to its ceiling, its outline the box grown by a set and a core wall, nothing inside
/// the box or on the landing, open at the core door to the door's head (the house floor's finish and the house door's
/// height), closed above the head and beside the door; the facts' core is its outline.
#[test]
fn gusts_core_shell_stands_round_the_house_hall() {
    let v = game_park_support::values().lobby;
    let (b, g) = &towers()[&TowerKey::Gust];
    let rows = shell(g);
    let top = ceiling(g);
    let (lo, hi) = rows
        .iter()
        .flat_map(|r| corners(&r.part))
        .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), q| {
            (lo.min(q.z), hi.max(q.z))
        });
    assert!(lo.abs() < NEAR && (hi - top).abs() < NEAR, "{lo} to {hi}");
    let (x, z) = outer();
    let rect: Vec<Vec2> = [[x[0], z[0]], [x[1], z[0]], [x[1], z[1]], [x[0], z[1]]]
        .iter()
        .map(|p| frame(&b.place, *p))
        .collect();
    let hull = crate_hull(rows.iter().flat_map(|r| corners(&r.part)).map(|q| q.plan()).collect());
    for q in &hull {
        assert!(within(&rect, *q, -NEAR), "{q:?} outside the shell's outline");
    }
    for p in &rect {
        assert!(
            hull.iter().any(|q| (*q - *p).length() < NEAR),
            "{p:?} no corner of the shell"
        );
    }
    let core = g
        .changes
        .iter()
        .find_map(|c| match c {
            StudyChange::HallFacts { core, .. } => Some(core.clone()),
            _ => None,
        })
        .unwrap();
    for p in &rect {
        assert!(
            core.iter().any(|q| (*q - *p).length() < NEAR),
            "{p:?} no corner of the facts' core"
        );
    }
    let held = |p: [f64; 2], h: f64| rows.iter().any(|r| holds(r, frame(&b.place, p).at_z(h)));
    let head = v.finish_t + v.door_h;
    let steps = |s: [f64; 2]| {
        let n = ((s[1] - s[0]) / SAMPLE) as usize;
        (1..n).map(move |i| s[0] + i as f64 * SAMPLE)
    };
    // The box and the landing are clear below the door's head.
    for (sx, sz) in [(HALL.box_x, HALL.box_z), (HALL.landing_x, HALL.landing_z)] {
        for px in steps(sx) {
            for pz in steps(sz) {
                for h in [SAMPLE, head - SAMPLE] {
                    assert!(!held([px, pz], h), "({px}, {pz}) at {h}: a shell row");
                }
            }
        }
    }
    // The door through the -x wall: open below its head, closed over it and beside it.
    let wall = mid([x[0], HALL.box_x[0]]);
    for pz in steps(HALL.door_z) {
        assert!(!held([wall, pz], head - SAMPLE), "the door shut at z {pz}");
        assert!(held([wall, pz], head + SAMPLE), "no head over the door at z {pz}");
    }
    for pz in [HALL.door_z[0] - SAMPLE, HALL.door_z[1] + SAMPLE] {
        assert!(held([wall, pz], SAMPLE), "no pier beside the door at z {pz}");
    }
}

/// The `Lobby` stop's volumes hold the shell's outline and the landing, from the floor to the ceiling, and the walks
/// in end at the landing's middle and go on to the core door's middle.
#[test]
fn gusts_lobby_volumes_and_walks_reach_the_core_door() {
    let (b, g) = &towers()[&TowerKey::Gust];
    let top = ceiling(g);
    let volumes: Vec<_> = g.stops.iter().filter(|s| s.floor == LOBBY).collect();
    assert_eq!(volumes.len(), 2, "GUST: the shell's and the landing's volumes");
    for v in &volumes {
        assert!(v.z[0].abs() < NEAR && (v.z[1] - top).abs() < NEAR, "{:?}", v.z);
    }
    let reserved = |p: Vec2| volumes.iter().any(|v| v.holds(p.at_z(1.0)));
    for r in shell(g) {
        for q in corners(&r.part) {
            let inward = frame(&b.place, [0.0, 0.0]) - q.plan();
            assert!(
                reserved(q.plan() + inward * (STEP / inward.length())),
                "{q:?} not reserved"
            );
        }
    }
    for (sx, sz) in [(HALL.box_x, HALL.box_z), (HALL.landing_x, HALL.landing_z)] {
        assert!(
            reserved(frame(&b.place, [mid(sx), mid(sz)])),
            "{sx:?} {sz:?} not reserved"
        );
    }
    let stand = frame(&b.place, [mid(HALL.landing_x), mid(HALL.landing_z)]);
    let door = frame(&b.place, [HALL.box_x[0], mid(HALL.door_z)]);
    let last = g.walks.iter().rfind(|w| w.name == WALK_CORE).unwrap();
    assert!(
        (last.to.plan() - stand).length() < NEAR,
        "the primary route ends at {:?}",
        last.to
    );
    assert!(
        g.walks.iter().any(|w| w.name != WALK_CORE
            && (w.from.plan() - stand).length() < NEAR
            && (w.to.plan() - door).length() < NEAR),
        "no walk from the landing to the core door"
    );
}

/// Every reserved volume says what it is: the storeys (NEEDLE's crown tier, GUST's junction), the leg stops' shells on
/// SKY GATE, and GUST's house elevator hall's shell and landing, the landing's outline the landing's rectangle.
#[test]
fn every_stop_volume_has_its_role() {
    let roles =
        |tower: TowerKey| -> Vec<(&str, StopRole)> { ground(tower).stops.iter().map(|s| (s.floor, s.role)).collect() };
    assert_eq!(
        roles(TowerKey::Gust),
        [
            (LOBBY, StopRole::Shell),
            (LOBBY, StopRole::Landing),
            (JUNCTION, StopRole::Storey)
        ]
    );
    assert_eq!(roles(TowerKey::Needle), [(SKY_FLOOR, StopRole::Storey)]);
    let gate = roles(TowerKey::SkyGate);
    assert!(!gate.is_empty(), "SKY GATE: its leg stops' volumes");
    assert!(gate.iter().all(|(_, r)| *r == StopRole::Shell), "SKY GATE: {gate:?}");
    let (b, g) = &towers()[&TowerKey::Gust];
    let landing = g.stops.iter().find(|s| s.role == StopRole::Landing).unwrap();
    let rect = [
        [HALL.landing_x[0], HALL.landing_z[0]],
        [HALL.landing_x[1], HALL.landing_z[0]],
        [HALL.landing_x[1], HALL.landing_z[1]],
        [HALL.landing_x[0], HALL.landing_z[1]],
    ];
    for p in rect {
        let q = frame(&b.place, p);
        assert!(
            landing.poly.iter().any(|c| (*c - q).length() < NEAR),
            "{p:?}: no corner of the landing"
        );
    }
}
