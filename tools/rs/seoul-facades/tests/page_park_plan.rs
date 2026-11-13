//! The SKY GATE park's page (`page::park_plan`), with its switch `PARK_RUNTIME` expected ON:
//! - round trip: a made-up plan renders to a page that reads back (luaupage's reader) as the same plan, its keys and
//!   its exported type's keys in the agreed order (catches a dropped, renamed or reordered key or field, a value
//!   written to the wrong field, a `face` written when it has none, and a type that doesn't match the value's shape);
//! - lattice: a value off the 3-decimal lattice is written rounded to 3 places, as the other pages write it (catches a
//!   writer that writes raw f64 text);
//! - the switch: with `PARK_RUNTIME` (on) the filler is called once, and the files are exactly `SkyGateParkPlan.luau`
//!   with the writer's text for its plan; with the switch logic off (`plan(false, ..)`) the run's park plan is none,
//!   the filler is never called and the run's park files are none (catches the page missing from the run while on,
//!   joining it while off, or a second filler call, so the switch is the one change that adds or drops it);
//! - the spill from the plan: with the switch logic on (`plan(true, ..)`, not the const), the plan's runtime
//!   (`ParkRuntime::read`) and the glow laid from it as stage 2 lays it (`run::park_hooks::glow`) carry
//!   `SPILL_POINTS` carriers on the glow's home element, each at the plan's point through the plan's frame and
//!   `Kit.Detail.SKY_SPILL_REACH` of `Kit.Light.SkySpill.Range` over the park's floor, and the runtime's fingerprint moves
//!   with a point (catches carriers off the plan's points, a frame field read wrong, or cached elements kept when the
//!   points move).
//!
//! Run: `cargo test -p seoul-facades --test page_park_plan` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Vec3;
use kit::Kit;
use luaupage::{Map, TypeExpr, Value, parse_page};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::ceiling::ceiling;
use seoul_facades::game::ceiling::glow::SPILL_POINTS;
use seoul_facades::lower::Placement;
use seoul_facades::page::hooks::Hook;
use seoul_facades::page::park_plan::{
    Axis, Box3, Deck, Edge, Frame, Guard, MODULE, PARK_RUNTIME, PLAN_LOCAL, PLAN_TYPE, ParkPlan, Pavilion, Point3,
    Pool, Post, Rect, RouteStep, Side, Stone, files, names, plan, write,
};
use seoul_facades::run::park_hooks::glow;
use seoul_facades::run::park_runtime::ParkRuntime;
use seoul_facades::study::ceiling::ceiling_art;

/// The fixture route's names (the filler's constant table stands in here).
const STEP_NAMES: [&str; 3] = ["kiosk", "landing", "stand"];
/// A folder the switch test names (nothing is written there).
const FOLDER: &str = "studio/context";
/// The repo's root: three folders above the crate.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// How far under the painting's lowest tile the spill test's carriers hang, studs.
const UNDER: f64 = 10.0;
/// Two lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-9;

fn rect(x0: f64, y0: f64, x1: f64, y1: f64) -> Rect {
    Rect { x0, y0, x1, y1 }
}

fn p3(x: f64, y: f64, z: f64) -> Point3 {
    Point3 { x, y, z }
}

/// A made-up plan on the lattice, with negatives, two or more entries in each list, both edge axes and sides, and
/// route steps with and without a `face`.
fn fixture() -> ParkPlan {
    ParkPlan {
        frame: Frame {
            plate_x: 12.5,
            plate_y: -340.125,
            site_x: 1701.25,
            site_y: -2.001,
            yaw: -209.037,
            y0: 615.4,
        },
        guard: Guard {
            rect: rect(-108.2, -60.5, 108.2, 60.5),
            shoe: 1.0,
            top: 4.5,
        },
        deck: Deck {
            rect: rect(-100.0, -50.0, -60.25, 50.0),
            rise: 1.0,
        },
        pool: Pool {
            rect: rect(-40.0, -30.0, 40.0, 10.0),
            landing: rect(-12.0, 8.0, -4.0, 14.0),
        },
        stones: vec![
            Stone {
                c: [-8.0, 6.977],
                l: 5.145,
                w: 4.666,
                yaw: -89.337,
            },
            Stone {
                c: [-4.021, 1.654],
                l: 4.72,
                w: 5.118,
                yaw: 12.0,
            },
        ],
        pavilion: Pavilion {
            plinth: rect(0.0, -12.0, 24.0, 12.0),
        },
        jeongja_route: vec![
            RouteStep {
                name: STEP_NAMES[0],
                x: 70.0,
                y: -20.5,
                level: 0.0,
                walk: true,
                face: None,
            },
            RouteStep {
                name: STEP_NAMES[1],
                x: -8.0,
                y: 11.0,
                level: 0.6,
                walk: true,
                face: Some([0.0, -1.0]),
            },
            RouteStep {
                name: STEP_NAMES[2],
                x: 3.5,
                y: 9.25,
                level: 2.0,
                walk: false,
                face: Some([0.707, -0.707]),
            },
        ],
        edges: vec![
            Edge {
                axis: Axis::X,
                line: 60.5,
                out: Side::Plus,
                a0: -108.2,
                a1: 108.2,
            },
            Edge {
                axis: Axis::Y,
                line: -108.2,
                out: Side::Minus,
                a0: -60.5,
                a1: 60.5,
            },
        ],
        box_: Box3 {
            x0: -110.0,
            y0: -62.0,
            z0: -1.5,
            x1: 110.0,
            y1: 62.0,
            z1: 40.0,
        },
        post: Post {
            at: p3(72.0, -22.0, 0.0),
            face: [-1.0, 0.0],
        },
        pickup: p3(70.0, -20.5, 0.0),
        hum: [p3(-30.0, 0.0, 3.0), p3(30.0, 0.0, 3.0)],
        spill: [
            [-80.0, -40.0],
            [0.0, -40.0],
            [80.0, -40.0],
            [-80.0, 0.0],
            [0.0, 0.0],
            [80.0, 0.0],
            [-80.0, 40.0],
            [0.0, 40.0],
            [80.0, 40.0],
        ],
    }
}

// The test's reader: the page's map back into a ParkPlan, each table keyed as the writer keys it.

fn field<'a>(m: &'a Map, key: &str) -> &'a Value {
    m.get(key).unwrap_or_else(|| panic!("no field {key}"))
}

fn map_of<'a>(m: &'a Map, key: &str) -> &'a Map {
    field(m, key).as_map().unwrap_or_else(|| panic!("{key} isn't a map"))
}

fn list_of<'a>(m: &'a Map, key: &str) -> &'a [Value] {
    match field(m, key) {
        Value::List(items) => items,
        v => panic!("{key} isn't a list: {v:?}"),
    }
}

fn n(m: &Map, key: &str) -> f64 {
    match field(m, key) {
        Value::Number(x) => x.value(),
        v => panic!("{key} isn't a number: {v:?}"),
    }
}

/// The map's keys are exactly `keys`, in order.
fn keys_are(m: &Map, keys: &[&str]) {
    assert_eq!(m.keys().collect::<Vec<_>>(), keys);
}

fn read_rect(m: &Map) -> Rect {
    keys_are(m, &names::RECT_FIELDS);
    let [x0, y0, x1, y1] = names::RECT_FIELDS.map(|k| n(m, k));
    Rect { x0, y0, x1, y1 }
}

fn read_pair(m: &Map, a: &str, b: &str) -> [f64; 2] {
    keys_are(m, &[a, b]);
    [n(m, a), n(m, b)]
}

fn read_point3(m: &Map) -> Point3 {
    keys_are(m, &[names::X, names::Y, names::Z]);
    p3(n(m, names::X), n(m, names::Y), n(m, names::Z))
}

fn read_step(m: &Map) -> RouteStep {
    let Value::Str(name) = field(m, names::NAME) else {
        panic!("a step's name isn't a string");
    };
    let name = *STEP_NAMES.iter().find(|s| **s == name).expect("a fixture name");
    let Value::Bool(walk) = field(m, names::WALK) else {
        panic!("a step's walk isn't a boolean");
    };
    let face = m
        .get(names::FACE)
        .map(|f| read_pair(f.as_map().unwrap(), names::DX, names::DY));
    let mut keys = vec![names::NAME, names::X, names::Y, names::LEVEL, names::WALK];
    if face.is_some() {
        keys.push(names::FACE);
    }
    keys_are(m, &keys);
    RouteStep {
        name,
        x: n(m, names::X),
        y: n(m, names::Y),
        level: n(m, names::LEVEL),
        walk: *walk,
        face,
    }
}

fn read_edge(m: &Map) -> Edge {
    keys_are(m, &[names::AXIS, names::LINE, names::OUT, names::A0, names::A1]);
    let axis = match field(m, names::AXIS) {
        Value::Str(s) if s == names::AXIS_X => Axis::X,
        Value::Str(s) if s == names::AXIS_Y => Axis::Y,
        v => panic!("axis {v:?}"),
    };
    let out = match n(m, names::OUT) {
        1.0 => Side::Plus,
        -1.0 => Side::Minus,
        v => panic!("out {v}"),
    };
    Edge {
        axis,
        line: n(m, names::LINE),
        out,
        a0: n(m, names::A0),
        a1: n(m, names::A1),
    }
}

fn read_plan(m: &Map) -> ParkPlan {
    keys_are(m, &names::KEYS);
    let frame = map_of(m, names::FRAME);
    keys_are(frame, &names::FRAME_FIELDS);
    let [plate_x, plate_y, site_x, site_y, yaw, y0] = names::FRAME_FIELDS.map(|k| n(frame, k));
    let guard = map_of(m, names::GUARD);
    keys_are(guard, &[names::RECT, names::SHOE, names::TOP]);
    let deck = map_of(m, names::DECK);
    keys_are(deck, &[names::RECT, names::RISE]);
    let pool = map_of(m, names::POOL);
    keys_are(pool, &[names::RECT, names::LANDING]);
    let pavilion = map_of(m, names::PAVILION);
    keys_are(pavilion, &[names::PLINTH]);
    let bx = map_of(m, names::BOX);
    keys_are(bx, &names::BOX_FIELDS);
    let [bx0, by0, bz0, bx1, by1, bz1] = names::BOX_FIELDS.map(|k| n(bx, k));
    let post = map_of(m, names::POST);
    keys_are(post, &[names::X, names::Y, names::Z, names::FACE]);
    let hum: Vec<Point3> = list_of(m, names::HUM)
        .iter()
        .map(|v| read_point3(v.as_map().unwrap()))
        .collect();
    let spill: Vec<[f64; 2]> = list_of(m, names::SPILL)
        .iter()
        .map(|v| read_pair(v.as_map().unwrap(), names::X, names::Y))
        .collect();
    ParkPlan {
        frame: Frame {
            plate_x,
            plate_y,
            site_x,
            site_y,
            yaw,
            y0,
        },
        guard: Guard {
            rect: read_rect(map_of(guard, names::RECT)),
            shoe: n(guard, names::SHOE),
            top: n(guard, names::TOP),
        },
        deck: Deck {
            rect: read_rect(map_of(deck, names::RECT)),
            rise: n(deck, names::RISE),
        },
        pool: Pool {
            rect: read_rect(map_of(pool, names::RECT)),
            landing: read_rect(map_of(pool, names::LANDING)),
        },
        stones: list_of(m, names::STONES)
            .iter()
            .map(|v| {
                let s = v.as_map().unwrap();
                keys_are(s, &[names::C, names::L, names::W, names::YAW]);
                Stone {
                    c: read_pair(map_of(s, names::C), names::X, names::Y),
                    l: n(s, names::L),
                    w: n(s, names::W),
                    yaw: n(s, names::YAW),
                }
            })
            .collect(),
        pavilion: Pavilion {
            plinth: read_rect(map_of(pavilion, names::PLINTH)),
        },
        jeongja_route: list_of(m, names::JEONGJA_ROUTE)
            .iter()
            .map(|v| read_step(v.as_map().unwrap()))
            .collect(),
        edges: list_of(m, names::EDGES)
            .iter()
            .map(|v| read_edge(v.as_map().unwrap()))
            .collect(),
        box_: Box3 {
            x0: bx0,
            y0: by0,
            z0: bz0,
            x1: bx1,
            y1: by1,
            z1: bz1,
        },
        post: Post {
            at: p3(n(post, names::X), n(post, names::Y), n(post, names::Z)),
            face: read_pair(map_of(post, names::FACE), names::DX, names::DY),
        },
        pickup: read_point3(map_of(m, names::PICKUP)),
        hum: hum.try_into().expect("two hum points"),
        spill: spill.try_into().expect("nine spill points"),
    }
}

/// The rendered page's plan map, after checking the page's shape: `--!strict`, one typed local `plan` of the exported
/// type, whose keys are the agreed ones, and `return plan`.
fn page_plan(text: &str) -> Map {
    let page = parse_page(text).unwrap();
    assert!(page.header.strict, "the page is --!strict");
    assert_eq!(page.typed.len(), 1);
    let typed = &page.typed[0];
    assert_eq!(typed.type_name, PLAN_TYPE);
    assert_eq!(typed.local, PLAN_LOCAL);
    let TypeExpr::Table(fields) = &typed.ty else {
        panic!("the exported type isn't a table");
    };
    let type_keys: Vec<String> = fields.iter().map(|f| format!("{:?}", f.key)).collect();
    let want: Vec<String> = names::KEYS
        .iter()
        .map(|k| format!("{:?}", luaupage::TypeKey::Name((*k).to_owned())))
        .collect();
    assert_eq!(type_keys, want, "the exported type's keys");
    assert!(matches!(&page.ret, Value::Expr(luaupage::Expr::Local(l)) if l == PLAN_LOCAL));
    typed.value.as_map().unwrap().clone()
}

#[test]
fn round_trip() {
    let plan = fixture();
    let module = write(&plan).unwrap();
    assert_eq!(module.name, MODULE);
    assert!(module.text.contains(&format!("ServerStorage.DalbitContext.{MODULE}")));
    assert!(module.text.contains(&format!("studio/context/{MODULE}.luau")));
    assert_eq!(read_plan(&page_plan(&module.text)), plan);
    assert_eq!(
        write(&plan).unwrap().text,
        module.text,
        "the same plan gives the same bytes"
    );
}

#[test]
fn lattice() {
    let mut plan = fixture();
    plan.frame.plate_x = 1.234_56;
    plan.frame.plate_y = -0.000_4;
    plan.guard.top = 4.500_000_000_1;
    let text = write(&plan).unwrap().text;
    assert!(text.contains("plateX = 1.235,"), "rounded to 3 places");
    assert!(text.contains("plateY = 0,"), "a value that rounds to zero is 0");
    assert!(
        text.contains("top = 4.5,"),
        "an f64 a hair off the lattice is its lattice value"
    );
    let read = read_plan(&page_plan(&text));
    assert_eq!(read.frame.plate_x, 1.235);
}

#[test]
fn the_switch() {
    // The switch state this test expects (ON): flipping it fails this build until the test is updated with it.
    const { assert!(PARK_RUNTIME, "this test expects the park page's switch ON") };
    let folder = Path::new(FOLDER);
    let off = plan(false, || panic!("the off switch calls no filler")).unwrap();
    assert!(off.is_none(), "off: no park plan");
    assert!(
        files(folder, off.as_ref()).unwrap().is_empty(),
        "off: the run's file list gains nothing"
    );
    let mut calls = 0;
    let on = plan(PARK_RUNTIME, || {
        calls += 1;
        Ok(fixture())
    })
    .unwrap();
    assert_eq!(calls, 1, "on: the filler is called once");
    let on_files = files(folder, on.as_ref()).unwrap();
    assert_eq!(on_files.len(), 1);
    assert_eq!(on_files[0].path, folder.join(format!("{MODULE}.luau")));
    assert_eq!(on_files[0].text, write(&fixture()).unwrap().text);
}

/// SKY GATE turned and moved, as it stands.
fn gate_place() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [1468.864, -616.338],
        yaw_deg: -209.037,
    }
}

#[test]
fn the_glow_hangs_the_spill_at_the_plans_points() {
    let repo = PathBuf::from(REPO);
    let kit = Kit::load(&repo).unwrap();
    let mut painting = ceiling(&ceiling_art(), &gate_place()).unwrap();
    let lowest = painting
        .rows
        .values()
        .flatten()
        .map(|r| r.part.centre.z - r.part.size.z / 2.0)
        .fold(f64::INFINITY, f64::min);
    let (probe, _) = ParkRuntime::read(&kit, &repo, &fixture()).unwrap();
    let hang = probe.spill_values.range * probe.spill_values.reach;
    let mut given = fixture();
    // The park's floor UNDER below the carriers' height, so they hang under the tiles.
    given.frame.y0 = datum::GROUND_Z + lowest - UNDER - hang;
    let mut calls = 0;
    let park = plan(true, || {
        calls += 1;
        Ok(given.clone())
    })
    .unwrap()
    .expect("on: a plan");
    assert_eq!(calls, 1, "one filler call");
    let (rt, print) = ParkRuntime::read(&kit, &repo, &park).unwrap();
    let hooks = glow(&mut painting, (&rt.spill, &rt.spill_values), &|_| 0).unwrap();
    let homes: Vec<_> = hooks
        .iter()
        .filter_map(|(id, h)| match h {
            Hook::SkyGlow(g) if !g.carriers.is_empty() => Some((*id, g.carriers.clone())),
            _ => None,
        })
        .collect();
    let [(home, carriers)] = homes.as_slice() else {
        panic!("{} elements hold carriers, not one", homes.len());
    };
    assert_eq!(carriers.len(), SPILL_POINTS, "a carrier per spill point");
    let f = &park.frame;
    let (s, c) = f.yaw.to_radians().sin_cos();
    for (row, p) in carriers.iter().zip(park.spill) {
        let (dx, dy) = (p[0] - f.plate_x, p[1] - f.plate_y);
        let want = Vec3::new(
            f.site_x + c * dx - s * dy,
            f.site_y + s * dx + c * dy,
            f.y0 + hang - datum::GROUND_Z,
        );
        let got = painting.rows[home][*row].part.centre;
        assert!(
            (got - want).length() < CLOSE,
            "carrier at {got:?}, the plan's point at {want:?}"
        );
    }
    let mut moved = park.clone();
    moved.spill[0][0] += 1.0;
    let (_, moved_print) = ParkRuntime::read(&kit, &repo, &moved).unwrap();
    assert_ne!(print, moved_print, "the runtime's fingerprint moves with a spill point");
}
