//! L3's lit rooms and glass backings (`game::rooms`), on synthetic glass prisms over the study's own lit-room grids:
//! each room's panel lies behind its face (inside the prism's outline, whichever way the outline turns), within the
//! face's extent, its front at `ROOM_SET` behind the glass plane, its size the lit rectangle's (less whole set-backs where
//! it meets a neighbouring face's panels) and its finish its tone's Kit entry; the backing covers its face at
//! `BACKING_SET` (less whole set-backs at the corners); no two panels of differing finish share a face plane; the counts are `face_rooms`'; a face thinner than
//! the part limit is counted, not dropped; only glass prisms get rows; NEEDLE's sky stop (its first crown tier's glass)
//! is clear, with no rows; each face's rows go to the element of its prism and side; a stop's reserved volume keeps
//! the rooms and backings whose panels it holds out.
//!
//! `cargo test -p seoul-facades --test game_rooms`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Vec2, Vec3};
use planar::{coplanar_overlap, sliver_area};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::checks::row_solid;
use seoul_facades::game::ground::{StopRole, StopVolume};
use seoul_facades::game::rooms::tone::{distinct_tones, tone_entry};
use seoul_facades::game::rooms::{BACKING_SET, ROOM_SET, rooms};
use seoul_facades::lower::Coplanar;
use seoul_facades::lower::PartRow;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::limits::{MIN_THICKNESS, PANEL_DEPTH};
use seoul_facades::lower::place::Placement;
use seoul_facades::lower::prism::{PrismCall, prism};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::needle::sites::CROWN_GLASS;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::faces::{GlassTex, face_rooms};
use seoul_facades::study::rooms::{LIT, RoomGrid, lit_textures};
use seoul_facades::study::{GlassFaces, GlassSide, PieceTag, Prim};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// Distances in plan space agree to this (studs; f64 over a few thousand studs).
const NEAR: f64 = 1e-6;
/// The rooms' Kit entries before the tone's number (the plan's section 12).
const ROOM_KEY: &str = "K:SeoulTowers.TowerRoom";
/// The backing's finish (the plan's section 6 item 1).
const BACKING_KEY: &str = "P:Hood";
/// The study's room tones as the plan's section 12 lists them, `TowerRoom1` to `TowerRoom13` in order.
const PLAN_TONES: [&str; 13] = [
    "#ffc27a", "#ffd49c", "#f0a85e", "#9a6e40", "#e6c8a0", "#ffc884", "#ffdcae", "#f2b26a", "#cfd6e2", "#ffd9a8",
    "#fff0d8", "#8a7458", "#e2e8f2",
];

fn tag(call: u32) -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 0,
        call,
    }
}

/// The rooms' element of the face on side `side` of the prism tagged `t`: one per prism and side.
fn element(t: &PieceTag, side: usize) -> seoul_facades::Result<ElementId> {
    Ok(ElementId::new(
        TowerKey::Gust,
        ElementKind::Slice,
        t.call,
        side as u32,
        0,
    ))
}

/// GUST's turn and a centre off the origin (the plan's section 7), so the frame rule is exercised.
fn place() -> Placement {
    Placement {
        tower: TowerKey::Gust,
        centre: [1460.116, 231.491],
        yaw_deg: 29.072,
    }
}

fn grids() -> [RoomGrid; 3] {
    lit_textures(&mut Lcg::new())
}

/// A glass prism over `outline` from `y0` to `y1`, its sides' draws spread over the three textures (made-up draws in
/// the study's ranges: a room 0.8 to 1.3 of a 28-stud cell over the 256-cell grid, `vo` a whole cell).
fn glass_prism(call: u32, outline: &[[f64; 2]], y0: f64, y1: f64) -> Prim {
    let mut run = 0.0;
    let sides = (0..outline.len())
        .map(|i| {
            let (a, b) = (outline[i], outline[(i + 1) % outline.len()]);
            let side = GlassSide {
                tex: GlassTex::ALL[i % GlassTex::ALL.len()],
                uo: 0.13 * i as f64,
                us: 1.0 / (28.0 * 256.0) * (0.8 + 0.1 * i as f64),
                vo: (17 * i) as f64 / 256.0,
                run,
            };
            run += (b[0] - a[0]).hypot(b[1] - a[1]);
            side
        })
        .collect();
    Prim::Prism {
        mat: Mat::Glass,
        tag: tag(call),
        pb: outline.to_vec(),
        pt: outline.to_vec(),
        y0,
        y1,
        caps: false,
        glass: Some(GlassFaces { sides }),
    }
}

/// A chamfered square, counterclockwise in the study's (x, z).
fn octagon() -> Vec<[f64; 2]> {
    vec![
        [-60.0, -100.0],
        [60.0, -100.0],
        [100.0, -60.0],
        [100.0, 60.0],
        [60.0, 100.0],
        [-60.0, 100.0],
        [-100.0, 60.0],
        [-100.0, -60.0],
    ]
}

/// Whether plan point `p` lies inside the placed convex `outline`.
fn inside(outline: &[[f64; 2]], p: Vec3) -> bool {
    let pts: Vec<Vec3> = outline.iter().map(|q| place().point([q[0], 0.0, q[1]])).collect();
    let side = |i: usize| {
        let (a, b) = (pts[i], pts[(i + 1) % pts.len()]);
        (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)
    };
    let signs: Vec<f64> = (0..pts.len()).map(side).collect();
    signs.iter().all(|s| *s > 0.0) || signs.iter().all(|s| *s < 0.0)
}

/// A plan point's distance from the glass plane through study points `a` and `b`, its position along it from `a`, and
/// its height.
fn on_face(a: [f64; 2], b: [f64; 2], p: Vec3) -> (f64, f64, f64) {
    let (pa, pb) = (place().point([a[0], 0.0, a[1]]), place().point([b[0], 0.0, b[1]]));
    let along = (pb - pa).normalise().unwrap();
    let d = p - pa;
    let flat = Vec3::new(d.x, d.y, 0.0);
    (along.cross(flat).z.abs(), flat.dot(along), p.z)
}

/// Whether a panel `got` long along a side, centred `at`, is the span `full` long centred `mid` less a whole number of
/// set-backs (`lower::set_back`: at a corner a panel's end steps off the neighbouring face's plane), each taken from one
/// end.
fn stepped(full: f64, mid: f64, got: f64, at: f64) -> bool {
    let set = coplanar().set;
    let short = full - got;
    let steps = (short / set).round();
    steps >= 0.0 && (short - steps * set).abs() < NEAR && (at - mid).abs() <= short / 2.0 + NEAR
}

fn check_outline(outline: &[[f64; 2]]) {
    let prim = glass_prism(7, outline, 280.0, 700.0);
    let g = grids();
    let got = rooms(
        std::slice::from_ref(&prim),
        &g,
        &place(),
        &element,
        &[],
        &[],
        coplanar(),
    )
    .unwrap();
    assert_eq!(got.out.rows.len(), outline.len(), "each side's rows in its own element");
    let mut lit = 0;
    let mut total = 0;
    for (side, face) in prim.glass_faces().into_iter().enumerate() {
        let rows = &got.out.rows[&element(&tag(7), side).unwrap()];
        let mut at = 0;
        let len = (face.b[0] - face.a[0]).hypot(face.b[1] - face.a[1]);
        let backing = &rows[at];
        at += 1;
        assert_eq!(backing.part.finish.to_string(), BACKING_KEY);
        assert!(!backing.flags.collide && backing.name.is_none());
        let (dist, s, y) = on_face(face.a, face.b, backing.part.centre);
        assert!(
            (dist - (BACKING_SET + PANEL_DEPTH / 2.0)).abs() < NEAR,
            "backing depth {dist}"
        );
        assert!(inside(outline, backing.part.centre), "the backing is behind its face");
        let size = backing.part.size;
        assert!(
            stepped(len, len / 2.0, size.y, s) && stepped(face.y1 - face.y0, (face.y0 + face.y1) / 2.0, size.z, y),
            "backing covers its face"
        );
        assert!((size.x - PANEL_DEPTH).abs() < NEAR);
        for room in face_rooms(&face, &g) {
            lit += 1;
            if (room.s[1] - room.s[0]).min(room.y[1] - room.y[0]) < MIN_THICKNESS {
                continue;
            }
            let row = &rows[at];
            at += 1;
            let (dist, s, y) = on_face(face.a, face.b, row.part.centre);
            assert!(
                (dist - (ROOM_SET + PANEL_DEPTH / 2.0)).abs() < NEAR,
                "room depth {dist}"
            );
            assert!(inside(outline, row.part.centre), "the room is behind its face");
            assert!(room.s[0] >= 0.0 && room.s[1] <= len + NEAR && room.y[0] >= face.y0 && room.y[1] <= face.y1);
            let size = row.part.size;
            assert!(
                stepped(room.s[1] - room.s[0], (room.s[0] + room.s[1]) / 2.0, size.y, s),
                "the room's place and width along its face"
            );
            assert!(
                stepped(room.y[1] - room.y[0], (room.y[0] + room.y[1]) / 2.0, size.z, y),
                "the room's place and height"
            );
            let entry = tone_entry(room.tex, room.tone).unwrap();
            assert_eq!(row.part.finish.to_string(), format!("{ROOM_KEY}{entry}"));
            assert!(!row.flags.collide && !row.flags.shadow && row.name.is_none());
        }
        assert_eq!(at, rows.len(), "every row of side {side} checked");
        total += rows.len();
    }
    let report = got.report;
    assert_eq!(report.faces, outline.len());
    assert_eq!(report.lit, lit, "the rooms are face_rooms'");
    assert_eq!(report.rooms + report.thin_rooms.count, lit);
    assert_eq!(report.backings, outline.len());
    assert_eq!(total, report.rooms + report.backings);
    assert!(report.rooms > 0, "the faces show rooms");
}

#[test]
fn rooms_and_backings_lie_behind_their_faces() {
    let ccw = octagon();
    check_outline(&ccw);
    let cw: Vec<[f64; 2]> = ccw.iter().rev().copied().collect();
    check_outline(&cw);
}

#[test]
fn a_face_thinner_than_a_part_is_counted() {
    let prim = glass_prism(1, &octagon(), 500.0, 500.0 + MIN_THICKNESS / 2.0);
    let g = grids();
    let got = rooms(
        std::slice::from_ref(&prim),
        &g,
        &place(),
        &element,
        &[],
        &[],
        coplanar(),
    )
    .unwrap();
    let lit: usize = prim.glass_faces().iter().map(|f| face_rooms(f, &g).len()).sum();
    let report = got.report;
    assert!(got.out.rows.is_empty());
    assert_eq!((report.rooms, report.backings), (0, 0));
    assert_eq!(report.thin_rooms.count, lit);
    assert_eq!(report.thin_backings.count, octagon().len());
    assert!(report.thin_backings.thinnest.unwrap() < MIN_THICKNESS);
}

#[test]
fn the_sky_stop_glass_is_clear() {
    let crown = |call: u32| {
        let mut prim = glass_prism(call, &octagon(), 3010.0, 3066.0);
        if let Prim::Prism { tag, .. } = &mut prim {
            *tag = PieceTag {
                builder: Builder::Needle,
                helper: Helper::Inline,
                site: CROWN_GLASS,
                call,
            };
        }
        prim
    };
    let g = grids();
    // The first crown tier: the sky stop, no rooms and no backing.
    let got = rooms(&[crown(0)], &g, &place(), &element, &[], &[], coplanar()).unwrap();
    assert!(got.out.rows.is_empty());
    assert_eq!((got.report.faces, got.report.clear), (octagon().len(), octagon().len()));
    assert_eq!((got.report.rooms, got.report.backings, got.report.lit), (0, 0, 0));
    // A later crown tier (its first piece after the first tier's sides) keeps its rooms.
    let later = octagon().len() as u32 * 2;
    let got = rooms(&[crown(later)], &g, &place(), &element, &[], &[], coplanar()).unwrap();
    assert_eq!(got.report.clear, 0);
    assert_eq!(got.report.backings, octagon().len());
    assert!(got.report.rooms > 0);
}

#[test]
fn only_glass_prisms_get_rows() {
    let solid = Prim::Prism {
        mat: Mat::Stone,
        tag: tag(2),
        pb: octagon(),
        pt: octagon(),
        y0: 0.0,
        y1: 100.0,
        caps: true,
        glass: None,
    };
    let quad = Prim::Quad {
        mat: Mat::Glass0,
        tag: tag(3),
        p: [[0.0, 0.0, 0.0], [10.0, 0.0, 0.0], [10.0, 14.0, 0.0], [0.0, 14.0, 0.0]],
    };
    let got = rooms(&[solid, quad], &grids(), &place(), &element, &[], &[], coplanar()).unwrap();
    assert!(got.out.rows.is_empty());
    assert_eq!(got.report.faces, 0);
}

#[test]
fn a_tone_is_its_kit_entry() {
    assert_eq!(distinct_tones(), PLAN_TONES);
    for tex in GlassTex::ALL {
        for tone in 0..LIT[tex.index()].tones.len() {
            let entry = tone_entry(tex, tone).unwrap();
            assert!(entry >= 1 && entry <= PLAN_TONES.len());
        }
    }
    // A tone two textures share is one entry; the later textures' tones go past the first's five.
    assert_eq!(tone_entry(GlassTex::Glass0, 3), Some(4));
    assert_eq!(tone_entry(GlassTex::Glass1, 3), Some(4));
    assert_eq!(tone_entry(GlassTex::Glass1, 0), Some(6));
    assert_eq!(tone_entry(GlassTex::Glass2, 2), Some(9));
    assert_eq!(tone_entry(GlassTex::Glass2, 4), Some(13));
    assert_eq!(tone_entry(GlassTex::Glass0, 5), None);
}

#[test]
fn a_stop_volume_keeps_rooms_and_backings_out() {
    let prim = glass_prism(7, &octagon(), 280.0, 700.0);
    let g = grids();
    let open = rooms(
        std::slice::from_ref(&prim),
        &g,
        &place(),
        &element,
        &[],
        &[],
        coplanar(),
    )
    .unwrap();
    let centres: Vec<Vec3> = open.out.rows.values().flatten().map(|r| r.part.centre).collect();
    let (lo, hi) = centres.iter().fold(
        (
            Vec3::new(f64::MAX, f64::MAX, f64::MAX),
            Vec3::new(f64::MIN, f64::MIN, f64::MIN),
        ),
        |(lo, hi), c| {
            (
                Vec3::new(lo.x.min(c.x), lo.y.min(c.y), lo.z.min(c.z)),
                Vec3::new(hi.x.max(c.x), hi.y.max(c.y), hi.z.max(c.z)),
            )
        },
    );
    let stop = StopVolume {
        floor: "SkyFloor",
        role: StopRole::Storey,
        poly: vec![
            Vec2::new(lo.x - 1.0, lo.y - 1.0),
            Vec2::new(hi.x + 1.0, lo.y - 1.0),
            Vec2::new(hi.x + 1.0, hi.y + 1.0),
            Vec2::new(lo.x - 1.0, hi.y + 1.0),
        ],
        z: [lo.z - 1.0, hi.z + 1.0],
    };
    let got = rooms(
        std::slice::from_ref(&prim),
        &g,
        &place(),
        &element,
        &[stop],
        &[],
        coplanar(),
    )
    .unwrap();
    assert!(got.out.rows.is_empty(), "nothing inside the stop's volume");
    assert_eq!(got.report.stopped_rooms, open.report.rooms);
    assert_eq!(got.report.stopped_backings, open.report.backings);
    assert_eq!((got.report.rooms, got.report.backings), (0, 0));
}

/// A square glass prism (square corners) lowered to its glass panels, then its rooms and backings placed against them:
/// no room or backing shares a face plane with a panel or another room of a different finish (`towers.coplanar`'s
/// predicate). Catches a panel's end left in the neighbouring glass face's outer plane, or two corner rooms' tops in one
/// plane (SKY GATE's and NEEDLE's 413 pairs).
#[test]
fn rooms_at_square_corners_share_no_plane_with_another_finish() {
    let v = coplanar();
    let square = vec![[-40.0, -40.0], [40.0, -40.0], [40.0, 40.0], [-40.0, 40.0]];
    let prim = glass_prism(9, &square, 280.0, 700.0);
    let Prim::Prism {
        mat,
        pb,
        pt,
        y0,
        y1,
        glass,
        ..
    } = &prim
    else {
        unreachable!("a glass prism");
    };
    let call = PrismCall {
        mat: *mat,
        pb,
        pt,
        y0: *y0,
        y1: *y1,
        glass: glass.as_ref(),
        openings: &[],
        tag: tag(9),
    };
    let glass_rows: Vec<PartRow> = prism(&call, &place())
        .unwrap()
        .parts
        .iter()
        .map(|(m, s)| PartRow::of(s, &finish(*m, TowerKey::Gust), tag(9)).unwrap())
        .collect();
    let fixed: Vec<&PartRow> = glass_rows.iter().collect();
    let got = rooms(
        std::slice::from_ref(&prim),
        &grids(),
        &place(),
        &element,
        &[],
        &fixed,
        v,
    )
    .unwrap();
    let mut all: Vec<&PartRow> = got.out.rows.values().flatten().map(|r| &r.part).collect();
    let panels = all.len();
    assert!(panels > 4, "the square shows rooms");
    all.extend(fixed);
    let polys: Vec<_> = all
        .iter()
        .map(|r| row_solid(r).unwrap().polyhedron().unwrap())
        .collect();
    for i in 0..panels {
        for j in i + 1..all.len() {
            if all[i].finish != all[j].finish {
                let hit = coplanar_overlap(&polys[i], &polys[j], v.tol, sliver_area(v.tol)).unwrap();
                assert!(
                    hit.is_none(),
                    "{:?} and {:?} share a plane",
                    all[i].centre,
                    all[j].centre
                );
            }
        }
    }
}
