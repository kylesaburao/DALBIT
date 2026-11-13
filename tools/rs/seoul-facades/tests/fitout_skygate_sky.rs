//! skygate-sky's park page content (`game::fitout::skygate_sky::park_plan`, brief 67) and its tea kiosk, from the
//! study, SKY GATE's placement and Kit as the `towers` run reads them. Each test names the failure it catches:
//!
//! - **frame:** three study points (the plinth, the landing, the first stone) placed by the lowering's rows and set in
//!   the world as `SeoulRowsRead.frame` sets them (`Kit.world(x, y, Root.z + z)`, Root.z read from SeoulPlan) land
//!   where FRAME takes the page's park-local points (BuildingFrame's formula). Catches the garden's reflection carried
//!   into the frame, a wrong yaw or site, and a wrong height datum.
//! - **walked legs:** each walked leg, sampled along its straight line, stands on walk surfaces (or the bare ledge for
//!   a step between two slabs), never over the water, steps no more than a riser, and keeps a path agent's radius
//!   (`Kit.Npc.AgentRadius`) off every standing study piece, plan section 4's pieces and the kiosk. Catches a leg
//!   through the pool, a bed, a bench, a bollard or the tea court.
//! - **scripted legs:** the stones' points on their stones, the landing's on the landing, the plinth's on the plinth
//!   and off the floor; from the plinth on, every leg and the stand clear the railing, the posts, the table and the
//!   cushions. Catches a hop through the furniture or a stone point in the water.
//! - **edges:** each edge on its guard's centre line, over the guards' run, outward. Catches an edge off the glass.
//! - **box:** BOX holds every walk surface and guard, and POST, PICKUP and every route point from its level to a
//!   standing avatar over it (`LifeGeo` reads the park's site only inside BOX). Catches a box that drops the forecourts
//!   or the attendant.
//! - **spill:** nine distinct points on a 3 x 3 grid over the garden's ground. Catches a grid off the garden.
//! - **kiosk:** every part under a standing head inside its plan footprint (the canopy over it may reach its
//!   overhang past it), the footprint clear of plan section 4's routes, the post inside it and the pickup outside on the
//!   paving; its counts (printed), two Seats facing the counter and its three lights; the page's element writer takes
//!   it and `towers.coplanar` passes over it. Catches a kiosk moved, turned or grown into a route, a stool facing along
//!   the counter, a finish that resolves to no look and two parts sharing a face plane.
//! - **the park plan's two states:** with the park's plan (`FitoutInputs::park`, which the run has with the switch
//!   `page::park_plan::PARK_RUNTIME` on) the package's build through the registry is the kiosk; without it the build
//!   is empty, not an error; a plan whose POST is off the kiosk fails the build. Each test sets the state it expects,
//!   not the const. Catches a kiosk built without the park's plan, the off state failing the run, or a kiosk built
//!   away from the plan's attendant.
//! - **page:** the real plan writes a page that reads back as the plan's own value. Catches a value the writer
//!   can't take.
//!
//! Run: `cargo test -p seoul-facades --test fitout_skygate_sky` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::sync::OnceLock;

use geom::Vec3;
use geom::frame::{Frame as GeomFrame, RowAngles};
use kit::Kit;
use luaupage::parse_page;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_facades::checks::Values;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar};
use seoul_facades::game::GameOut;
use seoul_facades::game::elements::Slot;
use seoul_facades::game::fitout::pieces::PieceValues;
use seoul_facades::game::fitout::skygate_sky::kiosk::values::KioskValues;
use seoul_facades::game::fitout::skygate_sky::kiosk::{self, LIGHT_CANOPY, LIGHT_CASE};
use seoul_facades::game::fitout::skygate_sky::kiosk_out;
use seoul_facades::game::fitout::skygate_sky::layout::{
    DECK_WALK_Z, KEEP_OUTS, KIOSK_ELEMENT, SPINE_X, local_rect, zone,
};
use seoul_facades::game::fitout::skygate_sky::park_plan_at;
use seoul_facades::game::fitout::skygate_sky::pavilion::pavilion;
use seoul_facades::game::fitout::skygate_sky::route::names;
use seoul_facades::game::fitout::skygate_sky::site::{Rect, Site, bottom, bounds, contains, rect, top};
use seoul_facades::game::fitout::{FitoutInputs, Stop, fitout, model_name, read_values};
use seoul_facades::game::park::pieces::box_row;
use seoul_facades::game::park::{OPEN_SITES, WALK_SITES};
use seoul_facades::lower::{PartRow, Placement};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::page::element::write_element;
use seoul_facades::page::hooks::HookValues;
use seoul_facades::page::park_plan::{ParkPlan, RouteStep, plan_value, write};
use seoul_facades::run::place::{forms, placement};
use seoul_facades::run::tower::ElementGame;
use seoul_facades::study::PieceTag;
use seoul_facades::study::park::{PY, site};
use seoul_towers::context::TowerContext;

/// The plan's numbers are on the 3-decimal lattice (site and yaw rounded): world points agree to this.
const WORLD_TOL: f64 = 0.01;
/// Positions computed two ways agree to this.
const EPS: f64 = 1e-6;
/// A walked leg is sampled this often.
const SAMPLE: f64 = 0.25;
/// The longest stretch of bare ledge a walked leg crosses: the step between two slabs (the deck's edge and the
/// forecourt's paving lie 0.9 apart, the study's 1-stud garden-plan margin at its scale).
const LEDGE_GAP: f64 = 1.0;
/// The garden's ground sites (beds, stone terraces, the pool's bed) and the water: never walked.
const NOT_WALK: [u32; 4] = [site::BEDS, site::BODIES, site::POOL_BED, site::WATER];
/// The garden's ground for the spill grid (the plan's own list).
const GROUND: [u32; 6] = [
    site::BEDS,
    site::BODIES,
    site::PAVING,
    site::STAIRS,
    site::DECK,
    site::POOL_BED,
];
/// Plan section 4's routes on LegB's side: the spine, the door approach (x 108 to 160, z +/-12) and the deck walk,
/// study x0, z0, x1, z1.
const ROUTES: [[f64; 4]; 3] = [
    [SPINE_X[0], -106.0, SPINE_X[1], 106.0],
    [108.0, -12.0, 160.0, 12.0],
    [-105.0, DECK_WALK_Z[0], 105.0, DECK_WALK_Z[1]],
];
/// SeoulPlan's module and the street's world height in it.
const SEOUL_PLAN: &str = "studio/context/SeoulPlan.luau";
const ROOT_Z: [&str; 2] = ["Root", "z"];

fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

struct World {
    kit: Kit,
    place: Placement,
    site: Site,
    plan: ParkPlan,
}

fn world() -> &'static World {
    static W: OnceLock<World> = OnceLock::new();
    W.get_or_init(|| {
        let repo = repo();
        let cx = TowerContext::load(&repo).unwrap();
        let all = forms(&cx).unwrap();
        World {
            kit: Kit::load(&repo).unwrap(),
            place: placement(TowerKey::SkyGate, &all[&TowerKey::SkyGate].form),
            site: Site::build().unwrap(),
            plan: park_plan_at(&repo).unwrap(),
        }
    })
}

fn kit_number(path: &[&str]) -> f64 {
    world().kit.number(path).unwrap()
}

fn step(name: &str) -> RouteStep {
    *world().plan.jeongja_route.iter().find(|s| s.name == name).unwrap()
}

/// FRAME's world point of the park-local (x, y, z) (BuildingFrame.plateToWorld).
fn frame_world(p: &ParkPlan, x: f64, y: f64, z: f64) -> Vec3 {
    let f = &p.frame;
    let (s, c) = f.yaw.to_radians().sin_cos();
    let (dx, dy) = (x - f.plate_x, y - f.plate_y);
    Vec3::new(f.site_x + c * dx - s * dy, f.y0 + z, -(f.site_y + s * dx + c * dy))
}

/// The distance from segment a-b to rect r in plan (0 when they meet).
fn seg_rect(a: [f64; 2], b: [f64; 2], r: &Rect) -> f64 {
    let n = ((b[0] - a[0]).hypot(b[1] - a[1]) / (SAMPLE / 4.0)).ceil().max(1.0) as usize;
    (0..=n)
        .map(|i| {
            let t = i as f64 / n as f64;
            let p = [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
            let dx = (r[0] - p[0]).max(p[0] - r[2]).max(0.0);
            let dy = (r[1] - p[1]).max(p[1] - r[3]).max(0.0);
            dx.hypot(dy)
        })
        .fold(f64::INFINITY, f64::min)
}

#[test]
fn frame_maps_study_points_to_their_placed_world_points() {
    let w = world();
    let p = &w.plan;
    let root_z = Kit::load_module(&repo(), SEOUL_PLAN, "SeoulPlan")
        .unwrap()
        .number(&ROOT_Z)
        .unwrap();
    let kit_y0 = kit_number(&["Y0"]);
    let finish = FinishKey::parse("P:Glass").unwrap();
    let tag = PieceTag {
        builder: Builder::Park,
        helper: Helper::Inline,
        site: 0,
        call: 0,
    };
    let stone1 = step(names::STONES[0]);
    let (plinth_box, landing_box, stone_box) = (
        w.site.first(site::PLINTH).unwrap(),
        w.site.first(site::LANDING).unwrap(),
        w.site.first(site::STONES).unwrap(),
    );
    let pr = &p.pavilion.plinth;
    let lr = &p.pool.landing;
    let cases = [
        (
            plinth_box,
            [(pr.x0 + pr.x1) / 2.0, (pr.y0 + pr.y1) / 2.0],
            step(names::PLINTH).level,
        ),
        (
            landing_box,
            [(lr.x0 + lr.x1) / 2.0, (lr.y0 + lr.y1) / 2.0],
            step(names::LANDING).level,
        ),
        (stone_box, p.stones[0].c, stone1.level),
    ];
    for (b, at, level) in cases {
        // The lowering's row of the study box, set in the world as SeoulRowsRead.frame sets it, at its top.
        let row = box_row(&w.place, b.lo, b.hi, finish.clone(), tag);
        let placed = Vec3::new(
            row.centre.x,
            kit_y0 + root_z + row.centre.z + row.size.z / 2.0,
            -row.centre.y,
        );
        let framed = frame_world(p, at[0], at[1], level);
        assert!(
            placed.distance(framed) < WORLD_TOL,
            "site {}: placed {placed:?}, framed {framed:?}",
            b.site()
        );
    }
}

#[test]
fn the_walked_legs_stand_on_walk_surfaces_and_clear_every_piece() {
    let w = world();
    let s = &w.site;
    let radius = kit_number(&["Npc", "AgentRadius"]);
    let (riser, avatar) = (kit_number(&["Plan", "STAIR_RISER"]), kit_number(&["Plan", "AVATAR_H"]));
    let route = &w.plan.jeongja_route;
    assert!(
        route[0].walk && route[0].name == names::PICKUP,
        "from the kiosk's pickup"
    );
    let mut blockers: Vec<(String, Rect, [f64; 2])> = s
        .boxes
        .iter()
        .filter(|b| {
            let at = b.site();
            !WALK_SITES.contains(&at) && !NOT_WALK.contains(&at) && !GROUND.contains(&at) && !OPEN_SITES.contains(&at)
        })
        .map(|b| (format!("study site {}", b.site()), rect(b), [bottom(b), top(b)]))
        .collect();
    for (what, r) in KEEP_OUTS {
        blockers.push((what.to_owned(), local_rect(r), [f64::NEG_INFINITY, f64::INFINITY]));
    }
    blockers.push((
        "the kiosk".to_owned(),
        kiosk::footprint(),
        [f64::NEG_INFINITY, f64::INFINITY],
    ));
    let walk: Vec<Rect> = s
        .boxes
        .iter()
        .filter(|b| WALK_SITES.contains(&b.site()))
        .map(rect)
        .collect();
    let ground: Vec<Rect> = s
        .boxes
        .iter()
        .filter(|b| NOT_WALK.contains(&b.site()))
        .map(rect)
        .collect();
    let water: Vec<Rect> = s.at(site::WATER).map(rect).collect();
    for pair in route.windows(2) {
        let (a, b) = (pair[0], pair[1]);
        if !b.walk {
            continue;
        }
        let len = (b.x - a.x).hypot(b.y - a.y);
        let n = (len / SAMPLE).ceil().max(1.0) as usize;
        let (mut bare, mut last) = (0.0, a.level);
        for i in 0..=n {
            let t = i as f64 / n as f64;
            let (x, y) = (a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
            assert!(
                !water.iter().any(|r| contains(r, x, y)),
                "{} -> {}: over the water at ({x}, {y})",
                a.name,
                b.name
            );
            let level = s.level(x, y);
            if level.is_none() {
                assert!(
                    !ground.iter().any(|r| contains(r, x, y)),
                    "{} -> {}: off the walks at ({x}, {y})",
                    a.name,
                    b.name
                );
                bare += len / n as f64;
                assert!(bare <= LEDGE_GAP, "{} -> {}: {bare} of bare ledge", a.name, b.name);
            } else {
                bare = 0.0;
            }
            let here = level.unwrap_or(0.0);
            assert!(
                (here - last).abs() <= riser + EPS,
                "{} -> {}: a step of {}",
                a.name,
                b.name,
                here - last
            );
            last = here;
        }
        assert!(
            walk.iter().any(|r| contains(r, b.x, b.y)),
            "{} stands on a walk",
            b.name
        );
        for (what, r, [z0, z1]) in &blockers {
            let low = a.level.min(b.level);
            if *z0 >= low + avatar || *z1 <= low + riser {
                continue;
            }
            let d = seg_rect([a.x, a.y], [b.x, b.y], r);
            assert!(d >= radius, "{} -> {} passes {d:.2} from {what}", a.name, b.name);
        }
    }
}

#[test]
fn the_scripted_legs_clear_the_pavilions_furniture() {
    let w = world();
    let pav = pavilion(&w.site).unwrap();
    let route = &w.plan.jeongja_route;
    let first = route.iter().position(|s| !s.walk).unwrap();
    assert_eq!(route[first].name, names::STONES[0], "scripted from the first stone");
    assert!(route[first..].iter().all(|s| !s.walk), "scripted to the end");
    assert_eq!(
        route.len(),
        first + names::STONES.len() + 3,
        "the stones, the plinth, the entry and the stand"
    );
    let landing = &w.plan.pool.landing;
    let lp = route[first - 1];
    assert!(
        lp.x > landing.x0 && lp.x < landing.x1 && lp.y > landing.y0 && lp.y < landing.y1,
        "the landing's point"
    );
    for (p, st) in route[first..].iter().zip(&w.plan.stones) {
        let (s, c) = st.yaw.to_radians().sin_cos();
        let (dx, dy) = (p.x - st.c[0], p.y - st.c[1]);
        let (u, v) = (c * dx + s * dy, -s * dx + c * dy);
        assert!(
            u.abs() <= st.l / 2.0 && v.abs() <= st.w / 2.0,
            "{} on its stone",
            p.name
        );
    }
    let plinth = step(names::PLINTH);
    assert!(contains(&pav.plinth, plinth.x, plinth.y) && !contains(&pav.floor, plinth.x, plinth.y));
    let things = pav.furniture();
    let inside = &route[first + names::STONES.len()..];
    for pair in inside.windows(2) {
        let (a, b) = (pair[0], pair[1]);
        for (what, r) in &things {
            let d = seg_rect([a.x, a.y], [b.x, b.y], r);
            println!("leg to {}: {d:.3} from a {what}", b.name);
            assert!(d > 0.0, "the leg to {} crosses a {what}", b.name);
        }
    }
    let stand = step(names::STAND);
    let face = stand.face.unwrap();
    assert!(face[0].hypot(face[1]) > 0.0, "the stand faces the table");
    let entry = step(names::ENTRY);
    assert!(entry.face.is_some(), "the entry sidesteps");
}

#[test]
fn the_edges_lie_on_the_guards() {
    let w = world();
    let guards: Vec<Rect> = w.site.at(site::GUARDS).map(rect).collect();
    let run = bounds(&guards).unwrap();
    assert_eq!(w.plan.edges.len(), 2);
    for e in &w.plan.edges {
        let mine: Vec<&Rect> = guards.iter().filter(|r| (r[1] + r[3]) * e.line > 0.0).collect();
        let kerb = mine
            .iter()
            .max_by(|a, b| (a[3] - a[1]).total_cmp(&(b[3] - b[1])))
            .unwrap();
        assert!(
            (e.line - (kerb[1] + kerb[3]) / 2.0).abs() < WORLD_TOL,
            "on the guard's centre line"
        );
        assert!(
            (e.a0 - run[0]).abs() < WORLD_TOL && (e.a1 - run[2]).abs() < WORLD_TOL,
            "over the guards' run"
        );
        let out = match e.out {
            seoul_facades::page::park_plan::Side::Plus => 1.0,
            seoul_facades::page::park_plan::Side::Minus => -1.0,
        };
        assert!(out * e.line > 0.0, "outward, away from the park");
    }
    let sound_z = kit_number(&["Detail", "SOUND_Z"]);
    for (h, e) in w.plan.hum.iter().zip(&w.plan.edges) {
        assert!((h.y - e.line).abs() < EPS && h.x >= e.a0 && h.x <= e.a1 && (h.z - sound_z).abs() < EPS);
    }
    assert!(w.plan.hum[0].y < 0.0, "HUM[1] is the -y (south, deck side) guard's");
}

#[test]
fn the_box_holds_the_park_and_the_attendant() {
    let w = world();
    let (b, p) = (&w.plan.box_, &w.plan);
    let avatar = kit_number(&["Plan", "AVATAR_H"]);
    let parts = w
        .site
        .boxes
        .iter()
        .filter(|x| WALK_SITES.contains(&x.site()) || x.site() == site::GUARDS);
    for r in parts.map(rect) {
        assert!(
            r[0] >= b.x0 - EPS && r[2] <= b.x1 + EPS && r[1] >= b.y0 - EPS && r[3] <= b.y1 + EPS,
            "{r:?}"
        );
    }
    let mut points = vec![
        (p.post.at.x, p.post.at.y, p.post.at.z),
        (p.pickup.x, p.pickup.y, p.pickup.z),
    ];
    points.extend(p.jeongja_route.iter().map(|s| (s.x, s.y, s.level)));
    for (x, y, z) in points {
        assert!(x > b.x0 && x < b.x1 && y > b.y0 && y < b.y1, "({x}, {y}) inside BOX");
        assert!(
            z >= b.z0 && z + avatar <= b.z1,
            "({x}, {y}) {z} to a standing avatar inside BOX"
        );
    }
    println!("BOX {b:?}");
}

#[test]
fn the_spill_grid_lies_over_the_garden() {
    let w = world();
    let ground: Vec<Rect> = w
        .site
        .boxes
        .iter()
        .filter(|b| GROUND.contains(&b.site()))
        .map(rect)
        .collect();
    let garden = bounds(&ground).unwrap();
    let key = |v: f64| (v * 1000.0).round() as i64;
    let xs: BTreeSet<i64> = w.plan.spill.iter().map(|p| key(p[0])).collect();
    let ys: BTreeSet<i64> = w.plan.spill.iter().map(|p| key(p[1])).collect();
    assert_eq!((xs.len(), ys.len()), (3, 3), "a 3 x 3 grid");
    for p in &w.plan.spill {
        assert!(contains(&garden, p[0], p[1]), "{p:?} over the garden");
    }
}

#[test]
fn the_kiosk_sits_in_its_plan_rect_clear_of_the_routes() {
    let w = world();
    let (v, _) = KioskValues::read(&w.kit).unwrap();
    let fp = kiosk::footprint();
    let floor = w.site.level((fp[0] + fp[2]) / 2.0, (fp[1] + fp[3]) / 2.0).unwrap();
    let (pieces, _) = PieceValues::read(&w.kit).unwrap();
    let inputs = FitoutInputs {
        t: &w.site.tower,
        place: &w.place,
        stops: &[],
        walks: &[],
        pieces: &pieces,
        values: None,
        park: Some(&w.plan),
    };
    let out = kiosk_out(&inputs, &v).unwrap();
    // Through the registry, with the park's plan: the run's reader gives the package its values, and its build is
    // the kiosk.
    let all = read_values(&w.kit).unwrap();
    assert_eq!(fitout(&inputs, &all).unwrap(), out, "the package's build is the kiosk");
    let mut moved = w.plan.clone();
    moved.post.at.x = moved.pickup.x;
    moved.post.at.y = moved.pickup.y;
    let off_post = FitoutInputs {
        park: Some(&moved),
        ..inputs
    };
    assert!(
        fitout(&off_post, &all).is_err(),
        "a plan's POST off the kiosk fails the build"
    );
    assert_eq!(
        all.prints[&TowerKey::SkyGate].len(),
        1,
        "its print joins SKY GATE's key only"
    );
    let id = Stop::SkyFloor.element(TowerKey::SkyGate, zone::FORECOURT_B_SOUTH, KIOSK_ELEMENT);
    assert_eq!(
        out.rows.keys().collect::<Vec<_>>(),
        vec![&id],
        "the tea court's element only"
    );
    assert_eq!(model_name(&Slot::of_id(&id)).unwrap(), "Fitout-SkyFloor-3-0");
    let (rows, lights) = (&out.rows[&id], &out.lights[&id]);
    // Each part's corners back in park-local terms (the placement's turn undone).
    let (s, c) = w.place.yaw_deg.to_radians().sin_cos();
    let [cx, cy] = w.place.centre;
    let avatar = kit_number(&["Plan", "AVATAR_H"]);
    let mut reach = [f64::INFINITY, f64::INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY];
    for row in rows {
        let p = &row.part;
        let angles = RowAngles {
            yaw: p.angles[0],
            pitch: p.angles[1],
            roll: p.angles[2],
        };
        let [u, vv, wv] = GeomFrame::from_row(p.centre, angles).axes();
        let half = [u * (p.size.x / 2.0), vv * (p.size.y / 2.0), wv * (p.size.z / 2.0)];
        for k in 0..8 {
            let sign = |bit: usize| if k & bit == 0 { -1.0 } else { 1.0 };
            let corner = p.centre + half[0] * sign(1) + half[1] * sign(2) + half[2] * sign(4);
            let (dx, dy) = (corner.x - cx, corner.y - cy);
            let (x, y) = (c * dx + s * dy, -s * dx + c * dy);
            // Under a standing head, inside the footprint; over it, the canopy may reach its overhang further.
            let grow = if corner.z - PY < floor + avatar {
                EPS
            } else {
                v.cart.canopy_over
            };
            assert!(
                x >= fp[0] - grow && x <= fp[2] + grow && y >= fp[1] - grow && y <= fp[3] + grow,
                "a part at ({x:.3}, {y:.3}, {:.3}) outside the kiosk's footprint {fp:?}",
                corner.z - PY
            );
            reach = [reach[0].min(x), reach[1].min(y), reach[2].max(x), reach[3].max(y)];
        }
    }
    println!("the kiosk's parts reach {reach:?} (its footprint {fp:?})");
    // Each Seat's sitter faces +x, at the counter (a Seat looks along its row's v).
    for row in rows.iter().filter(|r| r.flags.seat) {
        let p = &row.part;
        let angles = RowAngles {
            yaw: p.angles[0],
            pitch: p.angles[1],
            roll: p.angles[2],
        };
        let look = GeomFrame::from_row(p.centre, angles).axes()[1];
        let (x, y) = (c * look.x + s * look.y, -s * look.x + c * look.y);
        assert!(
            (x - 1.0).abs() < EPS && y.abs() < EPS,
            "a stool's sitter faces ({x:.3}, {y:.3})"
        );
    }
    // The page's element writer takes the kiosk's rows and lights.
    let game = ElementGame {
        rows: rows.clone(),
        lights: lights.clone(),
        ..ElementGame::default()
    };
    write_element(&id, &game, &HookValues::read(&w.kit).unwrap()).unwrap();
    // No two of its parts share a face plane across looks (`towers.coplanar`), every finish resolving to a look.
    let looks = Looks::load(&repo(), &w.kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(&w.kit).unwrap().coplanar_tol;
    let parts: Vec<PartRow> = rows.iter().map(|r| r.part.clone()).collect();
    let outcomes = coplanar(&[(id, &parts[..])], tol, &look, COUNT_TEXTURED_SAME_FINISH).unwrap();
    assert!(outcomes.iter().all(|o| o.passed), "{outcomes:?}");
    for r in ROUTES {
        let route = local_rect(r);
        let apart = fp[2] < route[0] || fp[0] > route[2] || fp[3] < route[1] || fp[1] > route[3];
        assert!(apart, "the kiosk enters plan section 4's route {r:?}");
    }
    let p = &w.plan;
    assert!(contains(&fp, p.post.at.x, p.post.at.y), "the post in the kiosk");
    assert!(!contains(&fp, p.pickup.x, p.pickup.y), "the pickup outside it");
    assert!(
        (p.pickup.z - floor).abs() < EPS && (p.post.at.z - floor).abs() < EPS,
        "on the paving"
    );
    assert_eq!(rows.iter().filter(|r| r.flags.seat).count(), 2, "two stools' Seats");
    let kinds: Vec<&str> = lights.iter().map(|l| l.class.as_str()).collect();
    assert_eq!(kinds.iter().filter(|k| k.ends_with(LIGHT_CASE)).count(), 2);
    assert_eq!(kinds.iter().filter(|k| k.ends_with(LIGHT_CANOPY)).count(), 1);
    assert_eq!(lights.len(), 3);
    println!("the kiosk: {} parts, {} lights, 2 Seats", rows.len(), lights.len());
}

#[test]
fn without_the_park_plan_the_package_builds_nothing() {
    let w = world();
    let (pieces, _) = PieceValues::read(&w.kit).unwrap();
    let inputs = FitoutInputs {
        t: &w.site.tower,
        place: &w.place,
        stops: &[],
        walks: &[],
        pieces: &pieces,
        values: None,
        park: None,
    };
    // Through the registry, without the park's plan: the package has its values and builds no row, light or sign.
    let all = read_values(&w.kit).unwrap();
    assert_eq!(
        fitout(&inputs, &all).unwrap(),
        GameOut::default(),
        "no kiosk without the park's plan"
    );
}

#[test]
fn the_real_plan_writes_a_page_that_reads_back() {
    let w = world();
    let module = write(&w.plan).unwrap();
    let page = parse_page(&module.text).unwrap();
    assert_eq!(page.typed[0].value, plan_value(&w.plan).unwrap());
    let names: BTreeSet<&str> = w.plan.jeongja_route.iter().map(|s| s.name).collect();
    assert_eq!(names.len(), w.plan.jeongja_route.len(), "each point named once");
    println!("FRAME {:?}", w.plan.frame);
    println!(
        "GUARD {:?}\nDECK {:?}\nPOOL {:?}",
        w.plan.guard, w.plan.deck, w.plan.pool
    );
    println!(
        "POST {:?}\nPICKUP {:?}\nHUM {:?}\nSPILL {:?}",
        w.plan.post, w.plan.pickup, w.plan.hum, w.plan.spill
    );
    for s in &w.plan.jeongja_route {
        println!("{s:?}");
    }
}
