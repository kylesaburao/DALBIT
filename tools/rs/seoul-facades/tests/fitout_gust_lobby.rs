//! GUST's ground hall fit-out (`game::fitout::gust_lobby`, `docs/detail-notes/64/fitout/gust-lobby/plan.md`), built
//! with its switch on through `build_hall` on GUST's ground level and its Kit values: off, the package builds nothing;
//! a package's values are its own type, and a change to one of its Kit values changes the values' fingerprint; a
//! piece's frame faces the study direction it is given though the placement is a reflection; the core shell and
//! landing it reserves are b6's, at the agreed rects; each column is its bands and two rings; nothing of the package
//! stands in a keep-out above the floor's finish, and no tile lies where the floor's finish may not; every route is
//! reached at `Plan.CLEAR_PRIMARY` and every zone at `Plan.CLEAR_AISLE` by the ground's walk flood over the ground, the
//! package's rows and the Lobby stop volumes (README section 4's standard). Run with
//! `cargo test -p seoul-facades --test fitout_gust_lobby`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use std::sync::OnceLock;

use geom::Vec3;
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::GameOut;
use seoul_facades::game::fitout::gust_lobby::frame::{FLOOR, StudyFrame};
use seoul_facades::game::fitout::gust_lobby::layout::{BLOCK, KeepKind, KeepOuts, Rect, Zone, block, columns};
use seoul_facades::game::fitout::gust_lobby::values::HallValues;
use seoul_facades::game::fitout::gust_lobby::{BUILT, NAME, PACKAGE, build_hall};
use seoul_facades::game::fitout::pieces::PieceValues;
use seoul_facades::game::fitout::{FitoutInputs, PackageValues};
use seoul_facades::game::ground::check::{corners, walks};
use seoul_facades::game::ground::{Ground, Inputs, LOBBY, StudyChange, StudyWall, WALK_CORE, layout};
use seoul_facades::names::ElementPart;

use ground_support::{Built, built, places, repo, storey};

/// The core shell's rect as b6 and the move agreed it (plan section 4's reserved block): the test's own copy, which
/// the inputs' Lobby stop volume must match.
const AGREED_SHELL: Rect = Rect::new([-20.02, 20.02], [-26.02, 26.02]);
/// The landing before the core door, as agreed.
const AGREED_LANDING: Rect = Rect::new([-30.0, -18.0], [-6.0, 6.0]);
/// Points closer than this are one (the pages' output lattice is coarser).
const NEAR: f64 = 1e-6;
/// The Kit text the fingerprint test changes, and what it puts before the value.
const CHANGED_KEY: &str = "\tRING_H = ";
const CHANGED_TO: &str = "\tRING_H = 1 + ";
/// Kit's entry module, the file holding [`CHANGED_KEY`].
const KIT_ENTRY: &str = "studio/build/Kit.luau";

/// GUST built and its ground level, its places, and the Kit values the package and pieces read, made once.
struct Hall {
    b: Built,
    g: Ground,
    pieces: PieceValues,
    values: PackageValues,
    v: HallValues,
}

fn hall() -> &'static Hall {
    static HALL: OnceLock<Hall> = OnceLock::new();
    HALL.get_or_init(|| {
        let b = built(TowerKey::Gust);
        let lobby = game_park_support::values().lobby;
        let rule = storey();
        let inputs = Inputs {
            places: &places()[&TowerKey::Gust],
            lobby: &lobby,
            storey: &rule,
        };
        let g = layout(&b.t, &b.bay, &b.place, &inputs).unwrap();
        let kit = Kit::load(&repo()).unwrap();
        let (pieces, _) = PieceValues::read(&kit).unwrap();
        let (values, _) = PackageValues::read(&kit).unwrap();
        let (v, _) = HallValues::read(&kit).unwrap();
        Hall {
            b,
            g,
            pieces,
            values,
            v,
        }
    })
}

/// The package's inputs on GUST's ground level.
fn inputs(h: &Hall) -> FitoutInputs<'_> {
    FitoutInputs {
        t: &h.b.t,
        place: &h.b.place,
        stops: &h.g.stops,
        walks: &h.g.walks,
        pieces: &h.pieces,
        ground: &h.g,
        places: &places()[&TowerKey::Gust],
        values: &h.values,
    }
}

/// The hall as built with the switch on, made once.
fn built_hall() -> &'static GameOut {
    static OUT: OnceLock<GameOut> = OnceLock::new();
    OUT.get_or_init(|| {
        let h = hall();
        build_hall(&inputs(h), &h.v).unwrap()
    })
}

/// A plan point's study rect footprint and its top, for each of a row's corners.
fn footprint(frame: &StudyFrame<'_>, part: &seoul_facades::lower::PartRow) -> (Rect, f64) {
    let pts = corners(part);
    let top = pts.iter().map(|p| p.z).fold(f64::NEG_INFINITY, f64::max);
    (Rect::bounds(pts.iter().map(|p| frame.study(*p).0)).unwrap(), top)
}

fn close(a: &Rect, b: &Rect) -> bool {
    a.x.iter()
        .chain(&a.z)
        .zip(b.x.iter().chain(&b.z))
        .all(|(p, q)| (p - q).abs() < NEAR)
}

#[test]
fn off_the_package_builds_nothing() {
    let out = (PACKAGE.build)(&inputs(hall())).unwrap();
    assert_eq!(out.rows.is_empty(), !BUILT);
}

#[test]
fn a_package_takes_only_its_own_values() {
    let h = hall();
    assert_eq!(h.values.own::<HallValues>(NAME).unwrap(), &h.v);
    assert!(h.values.own::<()>(NAME).is_err());
    assert!(h.values.own::<HallValues>("no such package").is_err());
}

#[test]
fn a_change_to_a_packages_kit_value_changes_the_fingerprint() {
    let kit = Kit::load(&repo()).unwrap();
    let root = std::path::PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join("fitout_gust_lobby_kit");
    for file in kit.files() {
        let to = root.join(file);
        std::fs::create_dir_all(to.parent().unwrap()).unwrap();
        let text = std::fs::read_to_string(repo().join(file)).unwrap();
        let text = if file == KIT_ENTRY {
            assert!(text.contains(CHANGED_KEY));
            text.replacen(CHANGED_KEY, CHANGED_TO, 1)
        } else {
            text
        };
        std::fs::write(&to, text).unwrap();
    }
    let changed = Kit::load(&root).unwrap();
    let (before, print_before) = PackageValues::read(&kit).unwrap();
    let (after, print_after) = PackageValues::read(&changed).unwrap();
    assert_ne!(print_before, print_after);
    let ring = |p: &PackageValues| p.own::<HallValues>(NAME).unwrap().ring_h;
    assert!((ring(&after) - ring(&before) - 1.0).abs() < NEAR);
}

#[test]
fn a_piece_faces_the_study_direction_it_is_given() {
    let h = hall();
    let frame = StudyFrame::new(&h.b.place);
    for facing in [[-1.0, 0.0], [1.0, 0.0], [0.0, 1.0], [0.0, -1.0], [0.6, -0.8]] {
        let f = frame.piece([10.0, 20.0], facing, FLOOR);
        let (at, z) = frame.study(f.origin);
        assert!((at[0] - 10.0).abs() < NEAR && (at[1] - 20.0).abs() < NEAR && (z - FLOOR).abs() < NEAR);
        let (ahead, _) = frame.study(f.origin + f.y());
        let d = [ahead[0] - at[0], ahead[1] - at[1]];
        assert!(
            (d[0] - facing[0]).abs() < NEAR && (d[1] - facing[1]).abs() < NEAR,
            "{facing:?}: {d:?}"
        );
        assert!(f.x().cross(f.y()).dot(Vec3::Z) > 0.0, "a piece is never mirrored");
    }
}

#[test]
fn the_shell_and_landing_are_b6s_at_the_agreed_rects() {
    let h = hall();
    let keep = KeepOuts::reserve(&inputs(h), &StudyFrame::new(&h.b.place), &h.v).unwrap();
    let (shell, landing) = (keep.shell.unwrap(), keep.landing.unwrap());
    assert!(close(&shell, &AGREED_SHELL), "{shell:?}");
    assert!(close(&landing, &AGREED_LANDING), "{landing:?}");
    let walk = keep.landing_walk().unwrap().rect;
    for (part, r) in block(&shell, &landing, &walk) {
        assert!(r.x[0] >= BLOCK.x[0] && r.x[1] <= BLOCK.x[1] && r.z[0] >= BLOCK.z[0] && r.z[1] <= BLOCK.z[1]);
        for kept in [shell, landing, walk] {
            assert!(!r.overlaps(&kept), "{part:?} {r:?} in {kept:?}");
        }
    }
}

#[test]
fn each_column_is_its_bands_and_two_rings() {
    let h = hall();
    let span =
        h.g.changes
            .iter()
            .find_map(|c| match c {
                StudyChange::HallFacts { floor, ceiling, .. } => Some(ceiling - floor),
                _ => None,
            })
            .unwrap();
    let bands = (span / h.v.band).round().max(1.0) as usize;
    let out = built_hall();
    let mut n = 0;
    for (id, rows) in &out.rows {
        let ElementPart::Element { f, .. } = id.part else {
            panic!("{id}: not an element");
        };
        if f == Zone::Structure.index() {
            assert_eq!(rows.len(), bands + 2, "{id}");
            n += 1;
        }
    }
    assert_eq!(n, columns().len());
}

#[test]
fn nothing_stands_in_a_keep_out_above_the_floors_finish() {
    let h = hall();
    let frame = StudyFrame::new(&h.b.place);
    let keep = KeepOuts::reserve(&inputs(h), &frame, &h.v).unwrap();
    let holes = keep.floor_holes();
    let finish_top = FLOOR + h.v.finish_t;
    let (mut tiles, mut parts) = (0, 0);
    for (id, rows) in &built_hall().rows {
        let ElementPart::Element { f, t, .. } = id.part else {
            panic!("{id}: not an element");
        };
        for row in rows {
            parts += 1;
            let (rect, top) = footprint(&frame, &row.part);
            if top <= finish_top + NEAR {
                tiles += 1;
                assert!(
                    holes.iter().all(|k| !k.overlaps(&rect)),
                    "{id}: a tile at {rect:?} in a hole"
                );
                continue;
            }
            let own = if f == Zone::Structure.index() {
                KeepKind::Column(t as usize)
            } else {
                panic!("{id}: only the columns stand above the floor's finish yet");
            };
            assert!(
                keep.meets(&rect, own).is_none(),
                "{id}: {rect:?} meets {:?}",
                keep.meets(&rect, own)
            );
        }
    }
    eprintln!(
        "elements {}, parts {parts}, floor finish parts {tiles}",
        built_hall().rows.len()
    );
}

#[test]
fn every_route_and_zone_is_reached_at_its_clear_width() {
    let h = hall();
    let frame = StudyFrame::new(&h.b.place);
    let mut g = h.g.clone();
    g.out.merge(built_hall().clone());
    for s in h.g.stops.iter().filter(|s| s.floor == LOBBY) {
        for i in 0..s.poly.len() {
            g.walls.push(StudyWall {
                at: [s.poly[i], s.poly[(i + 1) % s.poly.len()]],
                z: s.z,
            });
        }
    }
    let keep = KeepOuts::reserve(&inputs(h), &frame, &h.v).unwrap();
    let street = h.g.walks.iter().find(|w| w.name == WALK_CORE).unwrap().from;
    let at = |p: [f64; 2]| -> Vec3 { frame.point(p, FLOOR) };
    let ends: Vec<Vec3> = keep.routes.iter().flat_map(|r| r.ends()).map(at).collect();
    let r = walks(&g, street, h.v.clear_primary, &ends);
    let routes_unreached: Vec<String> = r
        .reached
        .iter()
        .enumerate()
        .filter(|(_, reached)| !**reached)
        .map(|(k, _)| {
            format!(
                "{} {:?} end {}",
                keep.routes[k / 2].what,
                keep.routes[k / 2].rect,
                k % 2
            )
        })
        .collect();
    let zones = keep.zones();
    let reach: Vec<Vec3> = zones.iter().map(|z| at(z.reach)).collect();
    let r = walks(&g, street, h.v.clear_aisle, &reach);
    let zones_unreached: Vec<_> = zones
        .iter()
        .zip(&r.reached)
        .filter(|(_, reached)| !**reached)
        .map(|(z, _)| z.zone)
        .collect();
    assert!(
        routes_unreached.is_empty() && zones_unreached.is_empty(),
        "routes not reached at {}: {routes_unreached:?}; zones not reached at {}: {zones_unreached:?}",
        h.v.clear_primary,
        h.v.clear_aisle
    );
    // Each reach point lies in its zone, the routes crossing it trimmed away.
    for z in &zones {
        let point = Rect::new([z.reach[0]; 2], [z.reach[1]; 2]).grown(NEAR);
        assert!(z.rects.iter().any(|r| r.overlaps(&point)), "{:?}", z.zone);
    }
}

/// Every route is clear on its whole rect: none crosses a keep-out the floor's finish stays out of (the shell, the
/// heads, the stair's opening, a door's tracks), as the plan's 12-clear routes are.
#[test]
fn no_route_crosses_a_fixed_element() {
    let h = hall();
    let keep = KeepOuts::reserve(&inputs(h), &StudyFrame::new(&h.b.place), &h.v).unwrap();
    let holes = keep.floor_holes();
    let crossing: Vec<String> = keep
        .routes
        .iter()
        .filter(|r| holes.iter().any(|k| k.overlaps(&r.rect)))
        .map(|r| format!("{} {:?}", r.what, r.rect))
        .collect();
    assert!(crossing.is_empty(), "{crossing:?}");
}

#[test]
fn study_inverts_the_placement() {
    let h = hall();
    let frame = StudyFrame::new(&h.b.place);
    for p in [[0.0, 0.0], [-36.0, 0.0], [276.0, -211.0], [-68.25, 197.0]] {
        for z in [FLOOR, h.v.finish_t] {
            let (back, height) = frame.study(h.b.place.point([p[0], z, p[1]]));
            assert!(
                (back[0] - p[0]).abs() < NEAR && (back[1] - p[1]).abs() < NEAR,
                "{p:?}: {back:?}"
            );
            assert!((height - z).abs() < NEAR);
        }
    }
}
