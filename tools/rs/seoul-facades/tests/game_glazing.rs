//! The window detail package (`game::glazing`, brief 64 item 31.3) on made-up pieces, and `game::detail_rows` on a
//! list with parts: a package's parts become rows in its own kind's element at their indices, each face in a plane
//! with a different finish stepped once by its layer past the stack of fixed faces that stands there, and none is
//! made near a row the show plays; a glass prism's blinds fill their cells' unlit strips at the lit panels' front
//! plane and its silhouettes stand in the free depth behind the glass, in about a third of the rooms; a loggia's parts and a louvre
//! face's stiles lie inside the recess the study's own pieces fill; no part reaches into a lift stop's reserved
//! volume; the transoms' lines and the closers' runs.
//!
//! Run: `cargo test -p seoul-facades --test game_glazing` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::glazing::blind::BLIND_T;
use seoul_facades::game::glazing::closer::open_runs;
use seoul_facades::game::glazing::louvre::STILES;
use seoul_facades::game::glazing::seed::{Use, generator};
use seoul_facades::game::glazing::silhouette::{CHANCE, free_depth};
use seoul_facades::game::glazing::transom::lines;
use seoul_facades::game::glazing::walk::{CORNER, HEAD};
use seoul_facades::game::glazing::{FLAGS, Glazed, Item, KIND, glazed};
use seoul_facades::game::ground::{StopRole, StopVolume};
use seoul_facades::game::layers::DetailLayer;
use seoul_facades::game::played::SHOW_CLEAR;
use seoul_facades::game::rooms::{BACKING_FINISH, ROOM_SET};
use seoul_facades::game::{DetailInputs, DetailPart, detail_rows};
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::limits::MIN_THICKNESS;
use seoul_facades::lower::solid::{Solid, cuboid};
use seoul_facades::lower::{Coplanar, PartRow, Placement};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::gust::sites::tier;
use seoul_facades::study::pieces::{loggia, louvres, vline};
use seoul_facades::study::poly::{Edge, F, edges, rect};
use seoul_facades::study::prism::PrismOpt;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::faces::face_rooms;
use seoul_facades::study::rooms::lit_textures;
use seoul_facades::study::{PieceTag, Tower};

const TOWER: TowerKey = TowerKey::Gust;
/// Distances agree to this (studs).
const NEAR: f64 = 1e-6;
/// The made-up block: a square of this side with its glass this far behind its faces, between these heights.
const SIDE: f64 = 400.0;
const REC: f64 = 12.0;
const LEVELS: [f64; 2] = [100.0, 380.0];
/// The made-up sites the pieces are drawn at.
const SITE_GLASS: u32 = 1;
const SITE_LOGGIA: u32 = 2;
const SITE_LOUVRES: u32 = 3;
/// GUST's chamfer lines' site, which the show plays (`game::show::play`), and where the made-up one stands on face 0.
const SITE_PLAYED: u32 = tier::SLOT_LINES;
const PLAYED_U: f64 = 60.0;
/// The loggia's and the louvres' extents on face 0: along it, and in height.
const LOGGIA_U: [f64; 2] = [150.0, 190.0];
const LOGGIA_Y: [f64; 2] = [100.0, 240.0];
const LOUVRE_Y: [f64; 2] = [300.0, 328.0];

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// GUST's turn and a centre off the origin, so the frames are exercised.
fn place() -> Placement {
    Placement {
        tower: TOWER,
        centre: [1460.116, 231.491],
        yaw_deg: 29.072,
    }
}

/// The made-up block: its glass prism behind a square's faces, a loggia and a louvre band on face 0.
fn block() -> (Tower, Edge) {
    let mut t = Tower::new();
    let mut rng = Lcg::new();
    t.cursor.set_builder(Builder::Gust);
    let outline = rect(SIDE, SIDE);
    let glass = rect(SIDE - 2.0 * REC, SIDE - 2.0 * REC);
    t.cursor.set_site(SITE_GLASS);
    let opt = PrismOpt {
        uv: Some(0.0),
        ..PrismOpt::default()
    };
    t.prism(&mut rng, Mat::Glass, &glass, &glass, LEVELS[0], LEVELS[1], opt)
        .unwrap();
    let face = edges(&outline)[0];
    t.cursor.set_site(SITE_LOGGIA);
    loggia(
        &mut t,
        &mut rng,
        &face,
        LOGGIA_U[0],
        LOGGIA_U[1],
        LOGGIA_Y[0],
        LOGGIA_Y[1],
        REC,
    )
    .unwrap();
    t.cursor.set_site(SITE_LOUVRES);
    louvres(&mut t, &face, LOUVRE_Y[0], LOUVRE_Y[1], REC, 0.0, face.l).unwrap();
    t.cursor.set_site(SITE_PLAYED);
    vline(&mut t, &face, PLAYED_U, LEVELS[0], LEVELS[1], 0.7).unwrap();
    (t, face)
}

/// The package's parts on the made-up block.
fn made(t: &Tower) -> Glazed {
    let place = place();
    let map = ElementMap::of(TOWER, t, &t.prims).unwrap();
    let inputs = DetailInputs {
        t,
        place: &place,
        map: &map,
        fixed: &[],
        stops: &[],
        coplanar: coplanar(),
        gate: None,
    };
    glazed(&inputs).unwrap()
}

/// A solid's extents `[lo, hi]` along the unit plan direction `axis`, from `origin`.
fn extent(solid: &Solid, origin: Vec3, axis: Vec3) -> [f64; 2] {
    let mid = (solid.centre - origin).dot(axis);
    let half: f64 = (0..3)
        .map(|i| solid.axes[i].dot(axis).abs() * solid.size[i] / 2.0)
        .sum();
    [mid - half, mid + half]
}

/// A solid's extents on `face` of the made-up block: along it from its start, in height, and out of it.
fn on_face(solid: &Solid, face: &Edge) -> [[f64; 2]; 3] {
    let p = place();
    let origin = p.point([face.a[0], 0.0, face.a[1]]);
    [
        extent(solid, origin, p.vector([face.e[0], 0.0, face.e[1]])),
        extent(solid, origin, p.vector([0.0, 1.0, 0.0])),
        extent(solid, origin, p.vector([face.n[0], 0.0, face.n[1]])),
    ]
}

fn parts_of(g: &Glazed, item: Item) -> Vec<&DetailPart> {
    g.parts.iter().filter(|(i, _)| *i == item).map(|(_, p)| p).collect()
}

#[test]
fn a_packages_parts_become_rows_in_its_kinds_element() {
    let (t, _) = block();
    let place = place();
    let map = ElementMap::of(TOWER, &t, &t.prims).unwrap();
    let v = coplanar();
    let tag = PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: SITE_GLASS,
        call: 0,
    };
    let steel = finish(Mat::Dark, TOWER);
    let stone = finish(Mat::Stone, TOWER);
    let (x, y) = (Vec3::new(1.0, 0.0, 0.0), Vec3::new(0.0, 1.0, 0.0));
    // A fixed stone block, and a part whose top face lies in the block's top plane, overlapping it.
    let block_row = PartRow::of(&cuboid(Vec3::new(0.0, 0.0, 5.0), x, y, [4.0, 4.0, 2.0]), &stone, tag).unwrap();
    let flush = cuboid(Vec3::new(1.0, 0.0, 5.5), x, y, [4.0, 2.0, 1.0]);
    let apart = cuboid(Vec3::new(40.0, 0.0, 5.0), x, y, [1.0, 2.0, 3.0]);
    let part = |at: [u32; 3], solid: Solid| DetailPart {
        at,
        solid,
        finish: steel.clone(),
        tag,
        layer: DetailLayer::Blind,
        flags: FLAGS,
        name: None,
    };
    let fixed = [&block_row];
    let inputs = DetailInputs {
        t: &t,
        place: &place,
        map: &map,
        fixed: &fixed,
        stops: &[],
        coplanar: v,
        gate: None,
    };
    let out = detail_rows(KIND, vec![part([1, 2, 3], flush), part([4, 5, 6], apart)], &inputs).unwrap();
    let ids: Vec<ElementId> = out.rows.keys().copied().collect();
    assert_eq!(
        ids,
        [
            ElementId::new(TOWER, ElementKind::Glazing, 1, 2, 3),
            ElementId::new(TOWER, ElementKind::Glazing, 4, 5, 6)
        ],
        "each part in its kind's element at its indices"
    );
    assert!(out.lights.is_empty());
    let row = |at: usize| {
        let rows = &out.rows[&ids[at]];
        assert_eq!(rows.len(), 1);
        assert_eq!((rows[0].flags, rows[0].name, rows[0].part.tag), (FLAGS, None, tag));
        assert_eq!(rows[0].part.finish, steel);
        rows[0].part.clone()
    };
    // The flush part yields to the fixed row: its top steps the set under the shared plane, its foot stays.
    let stepped = row(0);
    assert!(
        (stepped.size.z - (1.0 - v.set)).abs() < NEAR,
        "stepped to {:?}",
        stepped.size
    );
    assert!((stepped.centre.z - (5.5 - v.set / 2.0)).abs() < NEAR);
    let free = row(1);
    assert_eq!(
        (free.centre, free.size),
        (Vec3::new(40.0, 0.0, 5.0), Vec3::new(1.0, 2.0, 3.0))
    );
    // No parts, no elements.
    assert!(detail_rows(KIND, Vec::new(), &inputs).unwrap().rows.is_empty());
}

#[test]
fn a_face_steps_past_the_stack_in_its_plane_and_keeps_off_the_show() {
    let (t, _) = block();
    let place = place();
    let map = ElementMap::of(TOWER, &t, &t.prims).unwrap();
    let v = coplanar();
    let tag = PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: SITE_GLASS,
        call: 0,
    };
    let line = t.boxes.get(Mat::Line).unwrap()[0].tag;
    let (x, y) = (Vec3::new(1.0, 0.0, 0.0), Vec3::new(0.0, 1.0, 0.0));
    let row = |centre: Vec3, size: [f64; 3], mat: Mat, tag: PieceTag| {
        PartRow::of(&cuboid(centre, x, y, size), &finish(mat, TOWER), tag).unwrap()
    };
    // Two fixed rows side by side under one part: the first's top in the part's top plane, the second's a set
    // behind it, as a row that has stepped already stands. A third, far off, is a line the show plays.
    let level = row(Vec3::new(-2.0, 0.0, 5.0), [4.0, 4.0, 2.0], Mat::Stone, tag);
    let stepped = row(
        Vec3::new(2.0, 0.0, 5.0 - v.set / 2.0),
        [4.0, 4.0, 2.0 - v.set],
        Mat::Glass,
        tag,
    );
    let played = row(Vec3::new(100.0, 0.0, 5.0), [0.7, 0.7, 10.0], Mat::Line, line);
    let fixed = [&level, &stepped, &played];
    let inputs = DetailInputs {
        t: &t,
        place: &place,
        map: &map,
        fixed: &fixed,
        stops: &[],
        coplanar: v,
        gate: None,
    };
    let part = |at: u32, centre: Vec3, size: [f64; 3]| DetailPart {
        at: [at, 0, 0],
        solid: cuboid(centre, x, y, size),
        finish: finish(if at == 4 { Mat::Oak } else { Mat::Dark }, TOWER),
        tag,
        layer: if at == 4 { DetailLayer::Sill } else { DetailLayer::Blind },
        flags: FLAGS,
        name: None,
    };
    let near = 0.35 + 0.5 + SHOW_CLEAR;
    let parts = vec![
        part(0, Vec3::new(0.0, 0.0, 5.5), [6.0, 2.0, 1.0]),
        // Inside the played line, just inside its clearance, and just outside it.
        part(1, Vec3::new(100.0, 0.0, 5.0), [1.0, 1.0, 1.0]),
        part(2, Vec3::new(100.0 + near - 0.01, 0.0, 5.0), [1.0, 1.0, 1.0]),
        part(3, Vec3::new(100.0 + near + 0.01, 0.0, 5.0), [1.0, 1.0, 1.0]),
        // A part of a later layer and another finish over the same two fixed tops, crossing the first part.
        part(4, Vec3::new(0.0, 0.0, 5.5), [2.0, 3.0, 1.0]),
    ];
    let out = detail_rows(KIND, parts, &inputs).unwrap();
    let at = |b: u32| out.rows.get(&ElementId::new(TOWER, ElementKind::Glazing, b, 0, 0));
    // The part's top clears both fixed tops: two sets under the first's plane, one under the second's.
    let top = at(0).unwrap()[0].part.clone();
    assert!(
        (top.centre.z + top.size.z / 2.0 - (6.0 - 2.0 * v.set)).abs() < NEAR,
        "the top stands at {}",
        top.centre.z + top.size.z / 2.0
    );
    assert!((top.centre.z - top.size.z / 2.0 - 5.0).abs() < NEAR, "the foot stays");
    // The later layer's top stands in its own slot, clear of the first part's and of both fixed tops.
    let later = at(4).unwrap()[0].part.clone();
    let sets = (1 + DetailLayer::Sill.sets().unwrap()) as f64;
    assert!(
        (later.centre.z + later.size.z / 2.0 - (6.0 - sets * v.set)).abs() < NEAR,
        "the later layer's top stands at {}",
        later.centre.z + later.size.z / 2.0
    );
    assert!(
        at(1).is_none() && at(2).is_none(),
        "no part within the show's clearance"
    );
    assert_eq!(at(3).map(Vec::len), Some(1), "a part past the clearance is made");
}

#[test]
fn blinds_fill_their_strips_and_silhouettes_stand_in_the_free_depth() {
    let (t, _) = block();
    let g = made(&t);
    let grids = lit_textures(&mut Lcg::new());
    let prism = &t.prims[0];
    let outline = rect(SIDE - 2.0 * REC, SIDE - 2.0 * REC);
    let glass_edges = edges(&outline);
    let faces = prism.glass_faces();
    let set = coplanar().set;
    let (mut blinds, mut silhouettes, mut rooms, mut blinded) = (0, 0, 0, 0);
    let canopy = finish(Mat::Canopy, TOWER);
    let hood = FinishKey::parse(BACKING_FINISH).unwrap();
    for (side, face) in faces.iter().enumerate() {
        let edge = &glass_edges[side];
        let lit = face_rooms(face, &grids);
        rooms += lit.len();
        blinded += lit.iter().filter(|r| r.blind > 0).count();
        let slot = [0, side as u32 + 1, 0];
        let here = |item: Item| -> Vec<[[f64; 2]; 3]> {
            parts_of(&g, item)
                .into_iter()
                .filter(|p| p.at == slot)
                .map(|p| on_face(&p.solid, edge))
                .collect()
        };
        let strips = here(Item::Blind);
        for [s, y, d] in &strips {
            assert!(
                s[0] >= CORNER - NEAR && s[1] <= edge.l - CORNER + NEAR,
                "a blind along its face: {s:?}"
            );
            assert!(
                y[0] >= face.y0 - NEAR && y[1] <= face.y1 - HEAD + NEAR,
                "a blind in its face's height: {y:?}"
            );
            // Out of the face is positive, so behind the glass plane is negative: the front at the lit panels'.
            assert!(
                (d[1] + ROOM_SET).abs() < NEAR && (d[0] + ROOM_SET + BLIND_T).abs() < NEAR,
                "{d:?}"
            );
        }
        // Every room with a blind has its strip right over it, as wide as it (but one at the face's top or ends).
        let whole = |r: &&seoul_facades::study::rooms::faces::RoomRect| {
            r.blind > 0 && r.y[1] < face.y1 - HEAD - NEAR && r.s[0] >= CORNER && r.s[1] <= edge.l - CORNER
        };
        for room in lit.iter().filter(whole) {
            assert!(
                strips.iter().any(|[s, y, _]| (s[0] - room.s[0]).abs() < NEAR
                    && (s[1] - room.s[1]).abs() < NEAR
                    && (y[0] - room.y[1]).abs() < NEAR
                    && y[1] > y[0]),
                "no blind over the room at {:?} {:?}",
                room.s,
                room.y
            );
        }
        blinds += strips.len();
        let [front, rear] = free_depth(set);
        for [s, y, d] in here(Item::Silhouette) {
            assert!(
                (-d[1]) >= front - NEAR && (-d[0]) <= rear + NEAR,
                "a silhouette's depth: {d:?}"
            );
            assert!(
                lit.iter().any(|r| s[0] >= r.s[0] - NEAR
                    && s[1] <= r.s[1] + NEAR
                    && (y[0] - r.y[0]).abs() < NEAR
                    && y[1] <= r.y[1] + NEAR),
                "a silhouette outside every lit rectangle: {s:?} {y:?}"
            );
            silhouettes += 1;
        }
    }
    assert_eq!(blinds, g.counts.of(Item::Blind));
    assert_eq!(silhouettes, g.counts.of(Item::Silhouette));
    assert!(
        parts_of(&g, Item::Blind)
            .iter()
            .all(|p| p.finish == canopy && p.flags == FLAGS)
    );
    assert!(parts_of(&g, Item::Silhouette).iter().all(|p| p.finish == hood));
    assert!(blinds > 0 && blinded > 0, "{blinds} blinds, {blinded} blinded rooms");
    let share = silhouettes as f64 / rooms as f64;
    assert!(
        (share - CHANCE).abs() < 0.08,
        "{silhouettes} silhouettes in {rooms} rooms"
    );
    println!("made-up block: {rooms} rooms, {blinds} blinds, {silhouettes} silhouettes");
}

#[test]
fn a_loggias_parts_and_a_louvre_faces_stiles_lie_in_the_recess() {
    let (t, face) = block();
    let g = made(&t);
    let steel = finish(Mat::Dark, TOWER);
    let balconies = t.boxes.get(Mat::Rail).unwrap().len();
    let hanji = t.boxes.get(Mat::Hanji).map_or(0, <[_]>::len);
    assert!(
        balconies > 2 && hanji > 0 && hanji < balconies,
        "{balconies} balconies, {hanji} with hanji"
    );
    let loggia_parts = parts_of(&g, Item::Loggia);
    // An infill and a fascia each, and a door frame's three members where there is no hanji and it fits under the
    // posts' top (every balcony but the last has a floor over it).
    let frames = (loggia_parts.len() - 2 * balconies) / 3;
    assert_eq!(loggia_parts.len(), 2 * balconies + 3 * frames);
    assert!(
        frames >= balconies - hanji - 1 && frames <= balconies - hanji,
        "{frames} door frames"
    );
    for p in &loggia_parts {
        let [u, y, d] = on_face(&p.solid, &face);
        assert!(
            u[0] > LOGGIA_U[0] && u[1] < LOGGIA_U[1],
            "between the posts' centres: {u:?}"
        );
        assert!(
            y[0] > LOGGIA_Y[0] && y[1] < LOGGIA_Y[1],
            "in the loggia's height: {y:?}"
        );
        assert!(d[0] > -REC && d[1] < 0.0, "inside the recess: {d:?}");
        assert!(p.finish == steel && p.flags == FLAGS);
        assert!(p.solid.size.iter().all(|s| *s >= MIN_THICKNESS));
    }
    // A door stands a floor's share high on its slab: under the next slab.
    assert!(
        loggia_parts
            .iter()
            .all(|p| on_face(&p.solid, &face)[1][1] - on_face(&p.solid, &face)[1][0] < F)
    );
    let stiles = parts_of(&g, Item::Stile);
    assert_eq!(stiles.len(), STILES as usize, "one louvre face");
    for p in &stiles {
        let [u, y, d] = on_face(&p.solid, &face);
        assert!(u[0] > 0.0 && u[1] < face.l);
        assert!(y[0] > LOUVRE_Y[0] && y[1] < LOUVRE_Y[1], "within the band: {y:?}");
        assert!(d[0] > -REC && d[1] < 0.0, "inside the recess: {d:?}");
        assert_eq!(p.finish, steel);
    }
    // A made-up block has no blades, course joints or mullioned frames.
    for item in [Item::Sill, Item::Closer, Item::Transom] {
        assert_eq!(g.counts.of(item), 0);
    }
    assert_eq!(g.counts.total(), g.parts.len());
}

#[test]
fn no_part_reaches_into_a_stops_volume() {
    let (t, face) = block();
    let all = made(&t);
    // A stop over the loggia's lower half and the glass behind it, from the face plane to the block's middle.
    let p = place();
    let at = |u: f64, d: f64| {
        let q = p.point([
            face.a[0] + face.e[0] * u + face.n[0] * d,
            0.0,
            face.a[1] + face.e[1] * u + face.n[1] * d,
        ]);
        Vec2::new(q.x, q.y)
    };
    let (u, depth) = ([LOGGIA_U[0] - 20.0, LOGGIA_U[1] + 20.0], -SIDE / 2.0);
    let stop = StopVolume {
        floor: "SkyFloor",
        role: StopRole::Storey,
        poly: vec![at(u[0], 1.0), at(u[1], 1.0), at(u[1], depth), at(u[0], depth)],
        z: [LOGGIA_Y[0], (LOGGIA_Y[0] + LOGGIA_Y[1]) / 2.0],
    };
    let map = ElementMap::of(TOWER, &t, &t.prims).unwrap();
    let stops = [stop];
    let inputs = DetailInputs {
        t: &t,
        place: &p,
        map: &map,
        fixed: &[],
        stops: &stops,
        coplanar: coplanar(),
        gate: None,
    };
    let g = glazed(&inputs).unwrap();
    assert!(g.counts.stopped > 0, "the stop holds some parts");
    assert_eq!(g.counts.total() + g.counts.stopped, all.counts.total());
    for (item, part) in &g.parts {
        let [s, y, d] = on_face(&part.solid, &face);
        let apart = s[1] < u[0] || s[0] > u[1] || y[1] < stops[0].z[0] || y[0] > stops[0].z[1] || d[1] < depth;
        assert!(apart, "a {} in the stop: {s:?} {y:?} {d:?}", item.label());
    }
}

#[test]
fn a_frames_transoms_are_few_and_on_the_module() {
    // Four cells: every line. Five: every second. Eight: every third.
    assert_eq!(lines(100.0, 25.0), [25.0, 50.0, 75.0]);
    assert_eq!(lines(100.0, 20.0), [40.0, 80.0]);
    assert_eq!(lines(112.0, 14.0), [42.0, 84.0]);
    assert!(lines(10.0, 14.0).is_empty(), "one cell has no line");
    for h in [60.0, 102.0, 107.0, 111.0, 242.0, 500.0] {
        for pitch in [14.0, 20.0, 28.0] {
            let got = lines(h, pitch);
            assert!(got.len() <= 3, "{h} on {pitch}: {got:?}");
            let cell = h / (h / pitch).round();
            assert!(
                got.iter()
                    .all(|y| ((y / cell).round() * cell - y).abs() < NEAR && *y > 0.0 && *y < h)
            );
        }
    }
}

#[test]
fn a_closers_runs_are_the_open_stretches() {
    let shut: [[f64; 2]; 3] = [[0.0, 3.0], [20.0, 30.0], [60.5, 61.5]];
    let covered = |u: f64| shut.iter().any(|[a, b]| u >= *a && u <= *b);
    let near = |got: &[[f64; 2]], want: &[[f64; 2]]| {
        got.len() == want.len()
            && got
                .iter()
                .zip(want)
                .all(|(g, w)| (g[0] - w[0]).abs() <= 0.05 && (g[1] - w[1]).abs() <= 0.05)
    };
    let apart = open_runs(0.0, 100.0, 0.0, &covered);
    // The one-stud cover past 60 falls between two probes: the probes are 2 apart, so it parts no run.
    assert!(near(&apart, &[[3.0, 20.0], [30.0, 100.0]]), "{apart:?}");
    let bridged = open_runs(0.0, 100.0, 12.0, &covered);
    assert!(near(&bridged, &[[3.0, 100.0]]), "{bridged:?}");
    assert!(open_runs(0.0, 100.0, 0.0, &|_| true).is_empty());
    assert_eq!(open_runs(5.0, 9.0, 0.0, &|_| false), [[5.0, 9.0]]);
}

#[test]
fn a_pieces_draws_are_its_own() {
    let tag = |call: u32| PieceTag {
        builder: Builder::Gust,
        helper: Helper::GlassSlices,
        site: SITE_GLASS,
        call,
    };
    let first = |what: Use, call: u32, place: [u32; 2]| generator(what, &tag(call), place).rnd();
    assert_eq!(first(Use::Silhouette, 0, [1, 2]), first(Use::Silhouette, 0, [1, 2]));
    let draws = [
        first(Use::Silhouette, 0, [1, 2]),
        first(Use::Silhouette, 0, [1, 3]),
        first(Use::Silhouette, 0, [2, 2]),
        first(Use::Silhouette, 1, [1, 2]),
        first(Use::Door, 0, [1, 2]),
    ];
    for (i, a) in draws.iter().enumerate() {
        assert!((0.0..1.0).contains(a));
        assert!(draws[..i].iter().all(|b| b != a), "two pieces share a draw: {draws:?}");
    }
    // The draws spread: over many rooms, about the chance's share falls under it.
    let under = (0..3000)
        .filter(|i| first(Use::Silhouette, 7, [0, *i]) < CHANCE)
        .count();
    assert!((under as f64 / 3000.0 - CHANCE).abs() < 0.04, "{under} of 3000");
}
