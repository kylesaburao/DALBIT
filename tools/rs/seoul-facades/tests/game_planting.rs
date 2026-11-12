//! L4's planting on synthetic blobs of every kind, placed by a turned and moved tower so every check runs through the
//! frame rule: every blob is replaced exactly once; each blob's masses cover its centre, reach at least as far as the
//! study's icosahedron along the eight ground directions, up, and up at 45 degrees over each, and stay within its
//! ellipsoid grown by the kind's stated margin (`shapes::margin`); the connectors (a tree's trunk and limbs, branches,
//! twigs and ribs) are exempt, since they run to the trunk or under the canopy. Each row's finish is the plan's key for
//! its role and material, its flags as the module says, its place the piece's under the placement, and every row
//! (Balls included) goes through `seoul_core`'s row writer. The study's blobs here are drawn as the study draws them
//! (html lines at b6a96f5a4).
//!
//! Run: `cargo test -p seoul-facades --test game_planting` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;

use geom::Vec3;
use geom::frame::{RowAngles, row_rotation};
use seoul_core::ElementId as RowsElement;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::{ElementWriter, Ref, Shape};
use seoul_facades::FacadeError;
use seoul_facades::game::GameRow;
use seoul_facades::game::planting::plants::{Mass, Plant, PlantKind, plants};
use seoul_facades::game::planting::shapes::{Role, ico_long, ico_short, margin, pieces};
use seoul_facades::game::planting::{finish_key, planting};
use seoul_facades::lower::{LowerError, Placement};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::{PieceTag, Tagged, Tower};

/// Float agreement for values computed two ways (studs; far below anything a player sees).
const TOL: f64 = 1e-9;
/// Latitude and longitude steps when sampling a Ball's surface (both poles and the four ground axes included).
const LAT: usize = 24;
const LON: usize = 48;

/// The park's scale (`PS = 0.9`, html line 1160).
const PS: f64 = 0.9;

fn tag(builder: Builder, helper: Helper, site: u32, call: u32) -> PieceTag {
    PieceTag {
        builder,
        helper,
        site,
        call,
    }
}

/// A turned and moved tower.
fn place() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [-812.25, 1460.5],
        yaw_deg: -209.037,
    }
}

/// One element per first blob, so each element holds one plant's rows.
fn element_of(t: &PieceTag) -> ElementId {
    let builder = Builder::ALL.iter().position(|b| *b == t.builder).unwrap();
    ElementId::new(
        TowerKey::SkyGate,
        ElementKind::Park,
        t.site,
        t.call,
        u32::try_from(builder).unwrap(),
    )
}

fn blob(t: &mut Tower, mat: Mat, tag: PieceTag, v: [f64; 6]) {
    t.blobs.entry(mat).push(Tagged { piece: v, tag });
}

/// `tree(x, y, z, r)` (html line 285).
fn tree(t: &mut Tower, tag: PieceTag, x: f64, y: f64, z: f64, r: f64) {
    blob(t, Mat::Green, tag, [x, y + r * 0.8, z, r, r * 1.15, r]);
}

/// `gbox(T, 'trunk', ...)` as `boxW` draws it: a box `w` by `h` by `d` at (x, y, z).
fn trunk(t: &mut Tower, call: u32, x: f64, y: f64, z: f64, w: f64, h: f64) {
    let m = [w, 0.0, 0.0, 0.0, 0.0, h, 0.0, 0.0, 0.0, 0.0, w, 0.0, x, y, z, 1.0];
    t.boxes.entry(Mat::Trunk).push(Tagged {
        piece: m,
        tag: tag(Builder::Park, Helper::Inline, 1223, call),
    });
}

/// A tower with every kind: two `tree()` trees, an umbrella, a pine with three pads (one on its trunk), a red and a
/// green maple, a bamboo crown, a pink and a green azalea and a rock, at the study's sizes.
fn tower() -> Tower {
    let mut t = Tower::new();
    tree(
        &mut t,
        tag(Builder::Gust, Helper::PlantTerrace, 745, 0),
        120.0,
        640.0,
        -75.0,
        11.3,
    );
    tree(
        &mut t,
        tag(Builder::Gate, Helper::Tree, 1055, 0),
        -74.5,
        1858.0,
        118.5,
        4.0,
    );
    let umbrella = tag(Builder::Gate, Helper::Inline, 1065, 0);
    blob(&mut t, Mat::Canopy, umbrella, [-132.5, 2083.0, 82.15, 9.0, 1.5, 9.0]);
    trunk(&mut t, 0, 10.0, 1718.0, 20.0, 1.62, 34.0);
    trunk(&mut t, 1, -30.0, 1707.75, 5.0, 0.9, 13.5);
    trunk(&mut t, 2, -60.0, 1707.75, 5.0, 1.0, 13.5);
    let pad = |call| tag(Builder::Park, Helper::Inline, 1224, call);
    for (call, (x, y, z, r)) in [
        (13.0, 1715.0, 20.0, 5.3),
        (10.2, 1733.0, 20.2, 3.0),
        (6.0, 1720.0, 21.0, 4.0),
    ]
    .into_iter()
    .enumerate()
    {
        let call = u32::try_from(call).unwrap();
        blob(&mut t, Mat::Pine, pad(call), [x, y, z, r * PS, 1.3 * PS, r * PS]);
    }
    let leaf = |call| tag(Builder::Park, Helper::Inline, 1228, call);
    let clump = |x: f64, y: f64, z: f64, l: f64| [x, y, z, l * 1.5 * PS, l * 0.9 * PS, l * 1.5 * PS];
    blob(&mut t, Mat::Maple, leaf(0), clump(-27.0, 1716.0, 6.0, 2.1));
    blob(&mut t, Mat::Maple, leaf(1), clump(-31.5, 1713.0, 3.0, 1.2));
    blob(&mut t, Mat::Green, leaf(2), clump(-62.0, 1717.0, 7.0, 2.8));
    let crown = tag(Builder::Park, Helper::Inline, 1233, 0);
    blob(
        &mut t,
        Mat::Bamboo,
        crown,
        [19.89, 1724.994, 70.38, 1.953, 3.906, 1.953],
    );
    let azalea = |call| tag(Builder::Park, Helper::Inline, 1235, call);
    blob(
        &mut t,
        Mat::Azalea,
        azalea(0),
        [-70.47, 1703.61, -40.32, 0.9, 0.9 * 0.7 * PS, 0.9],
    );
    blob(
        &mut t,
        Mat::Green,
        azalea(1),
        [-54.9, 1701.81, -91.71, 1.35, 0.945, 1.35],
    );
    let rock = tag(Builder::Park, Helper::Inline, 1236, 0);
    blob(&mut t, Mat::Rock, rock, [-29.61, 1706.616, 13.86, 0.594, 0.324, 0.918]);
    t
}

fn blob_tags(t: &Tower) -> Vec<PieceTag> {
    let mut tags: Vec<PieceTag> = t.blobs.iter().flat_map(|(_, v)| v.iter().map(|b| b.tag)).collect();
    tags.sort();
    tags
}

/// The blob of each tag with its plant's kind.
fn masses(t: &Tower) -> BTreeMap<PieceTag, (Mass, PlantKind)> {
    plants(t)
        .unwrap()
        .into_iter()
        .flat_map(|p| p.masses.iter().map(|m| (m.tag, (*m, p.kind))).collect::<Vec<_>>())
        .collect()
}

/// A blob's ellipsoid in plan space: its centre, and its axes each over its semi-axis.
struct Ellipsoid {
    centre: Vec3,
    axes: [Vec3; 3],
    semi: [f64; 3],
}

impl Ellipsoid {
    fn of(m: &Mass, place: &Placement) -> Self {
        Self {
            centre: place.point(m.centre.to_array()),
            axes: [Vec3::X, Vec3::Y, Vec3::Z].map(|a| place.vector(a.to_array())),
            semi: m.semi.to_array(),
        }
    }

    /// A point's ellipsoidal radius (1 on the surface).
    fn radius(&self, p: Vec3) -> f64 {
        let d = p - self.centre;
        (0..3)
            .map(|i| (d.dot(self.axes[i]) / self.semi[i]).powi(2))
            .sum::<f64>()
            .sqrt()
    }
}

/// A row's centre, plan axes and half sizes.
fn frame(row: &GameRow) -> (Vec3, [Vec3; 3], [f64; 3]) {
    let [yaw, pitch, roll] = row.part.angles;
    let r = row_rotation(RowAngles { yaw, pitch, roll });
    let s = row.part.size;
    (
        row.part.centre,
        [r.column(0), r.column(1), r.column(2)],
        [s.x / 2.0, s.y / 2.0, s.z / 2.0],
    )
}

/// The points that bound a row: a block's eight corners, a Ball's sampled surface, a Cylinder's sampled rims.
fn hull(row: &GameRow) -> Vec<Vec3> {
    let (c, axes, half) = frame(row);
    let mut out = Vec::new();
    if row.part.shape == Shape::Ball {
        for i in 0..=LAT {
            let lat = std::f64::consts::PI * (i as f64 / LAT as f64 - 0.5);
            for j in 0..LON {
                let lon = std::f64::consts::TAU * j as f64 / LON as f64;
                let n = Vec3::new(lat.cos() * lon.cos(), lat.cos() * lon.sin(), lat.sin());
                out.push(c + n * half[0]);
            }
        }
    } else if row.part.shape == Shape::Cyl {
        let r = half[1].min(half[2]);
        for j in 0..LON {
            let lon = std::f64::consts::TAU * j as f64 / LON as f64;
            let radial = axes[1] * (r * lon.cos()) + axes[2] * (r * lon.sin());
            for end in [-1.0, 1.0] {
                out.push(c + axes[0] * (end * half[0]) + radial);
            }
        }
    } else {
        for sx in [-1.0, 1.0] {
            for sy in [-1.0, 1.0] {
                for sz in [-1.0, 1.0] {
                    out.push(c + axes[0] * (sx * half[0]) + axes[1] * (sy * half[1]) + axes[2] * (sz * half[2]));
                }
            }
        }
    }
    out
}

/// Whether a row holds `p`.
fn holds(row: &GameRow, p: Vec3) -> bool {
    let (c, axes, half) = frame(row);
    let d = p - c;
    if row.part.shape == Shape::Ball {
        return d.length() <= half[0] + TOL;
    }
    if row.part.shape == Shape::Cyl {
        let along = d.dot(axes[0]);
        return along.abs() <= half[0] + TOL && (d - axes[0] * along).length() <= half[1].min(half[2]) + TOL;
    }
    (0..3).all(|i| d.dot(axes[i]).abs() <= half[i] + TOL)
}

/// How far a row reaches along the unit `dir`.
fn support(row: &GameRow, dir: Vec3) -> f64 {
    let (c, axes, half) = frame(row);
    if row.part.shape == Shape::Ball {
        return c.dot(dir) + half[0];
    }
    if row.part.shape == Shape::Cyl {
        let along = axes[0].dot(dir);
        return c.dot(dir) + along.abs() * half[0] + half[1].min(half[2]) * (1.0 - along * along).max(0.0).sqrt();
    }
    c.dot(dir) + (0..3).map(|i| axes[i].dot(dir).abs() * half[i]).sum::<f64>()
}

fn is_connector(row: &GameRow) -> bool {
    let key = row.part.finish.to_string();
    [Role::Trunk, Role::Rib]
        .iter()
        .any(|r| Some(key.as_str()) == finish_key(*r, Mat::Green))
}

/// Whether a row is a rebuilt park trunk's (its source a trunk box, not a blob): `tests/game_garden_rebuilt.rs`
/// checks those.
fn is_stem(t: &Tower, row: &GameRow) -> bool {
    let trunks = t.boxes.get(Mat::Trunk).unwrap_or_default();
    trunks.iter().any(|b| b.tag == row.part.tag)
}

#[test]
fn every_blob_is_in_exactly_one_plant() {
    let t = tower();
    let all = plants(&t).unwrap();
    let mut tags: Vec<PieceTag> = all.iter().flat_map(|p| p.masses.iter().map(|m| m.tag)).collect();
    tags.sort();
    assert_eq!(tags, blob_tags(&t));
    let mut kinds: BTreeMap<PlantKind, Vec<usize>> = BTreeMap::new();
    for p in &all {
        kinds.entry(p.kind).or_default().push(p.masses.len());
    }
    let want = [
        (PlantKind::Tree, vec![1, 1]),
        (PlantKind::Pine, vec![3]),
        (PlantKind::Maple, vec![2, 1]),
        (PlantKind::Bamboo, vec![1]),
        (PlantKind::Azalea, vec![1, 1]),
        (PlantKind::Rock, vec![1]),
        (PlantKind::Umbrella, vec![1]),
    ];
    assert_eq!(kinds, want.into_iter().collect());
}

#[test]
fn pads_and_clumps_hang_on_their_nearest_trunk() {
    let all = plants(&tower()).unwrap();
    let hung: Vec<(PlantKind, [f64; 2])> = all.iter().filter_map(|p| p.trunk.map(|tr| (p.kind, tr.axis))).collect();
    assert_eq!(
        hung,
        [
            (PlantKind::Pine, [10.0, 20.0]),
            (PlantKind::Maple, [-30.0, 5.0]),
            (PlantKind::Maple, [-60.0, 5.0])
        ]
    );
    let green_maple = all
        .iter()
        .find(|p| p.kind == PlantKind::Maple && p.masses[0].mat == Mat::Green);
    assert!(green_maple.is_some(), "the green clump is a maple's, by its site");
}

#[test]
fn each_object_has_its_parts() {
    let want = |p: &Plant| -> usize {
        match p.kind {
            PlantKind::Tree => 8,
            // the pine's middle pad sits on its trunk: no branch
            PlantKind::Pine => 4 + 3 + 4,
            PlantKind::Maple => 4 * p.masses.len(),
            PlantKind::Bamboo | PlantKind::Azalea => 3,
            PlantKind::Rock => 2,
            PlantKind::Umbrella => 4,
        }
    };
    for p in plants(&tower()).unwrap() {
        let ps = pieces(&p).unwrap();
        assert_eq!(ps.len(), want(&p), "{:?}", p.kind);
        // the Sky Garden builds its pads and azaleas of Cylinders; every other mass is Balls or Blocks
        let round = matches!(p.kind, PlantKind::Pine | PlantKind::Azalea);
        for piece in ps.iter().filter(|q| q.role == Role::Mass) {
            assert_eq!(piece.shape == Shape::Cyl, round, "{:?}", p.kind);
        }
    }
}

#[test]
fn masses_cover_their_blob_and_stay_within_the_margin() {
    let (t, place) = (tower(), place());
    let out = planting(&t, &place, &element_of).unwrap();
    let blobs = masses(&t);
    let mut by_blob: BTreeMap<PieceTag, Vec<&GameRow>> = BTreeMap::new();
    for row in out.rows.values().flatten().filter(|r| !is_stem(&t, r)) {
        assert!(
            blobs.contains_key(&row.part.tag),
            "a row of no blob: {:?}",
            row.part.tag
        );
        if !is_connector(row) {
            by_blob.entry(row.part.tag).or_default().push(row);
        }
    }
    assert_eq!(by_blob.keys().copied().collect::<Vec<_>>(), blob_tags(&t));
    for (tag, rows) in &by_blob {
        let (mass, kind) = blobs[tag];
        let e = Ellipsoid::of(&mass, &place);
        assert!(
            rows.iter().any(|r| holds(r, e.centre)),
            "{kind:?} {tag:?}: centre uncovered"
        );
        let worst = rows
            .iter()
            .flat_map(|r| hull(r))
            .map(|p| e.radius(p))
            .fold(0.0, f64::max);
        assert!(
            worst <= 1.0 + margin(kind) + TOL,
            "{kind:?} {tag:?}: reaches {worst} of its ellipsoid"
        );
        for d in directions() {
            let dir = e.axes[0] * d.x + e.axes[1] * d.y + e.axes[2] * d.z;
            let far = rows.iter().map(|r| support(r, dir)).fold(f64::MIN, f64::max) - e.centre.dot(dir);
            let ico = icosahedron(e.semi).iter().map(|v| v.dot(d)).fold(f64::MIN, f64::max);
            assert!(
                far >= ico - TOL,
                "{kind:?} {tag:?}: reaches {far} along {d:?}, the study {ico}"
            );
        }
    }
}

/// The study's directions the masses must reach as far along: the eight ground directions at 0 and 45 degrees up, and
/// up.
fn directions() -> Vec<Vec3> {
    let mut out = vec![Vec3::Y];
    for k in 0..8 {
        let az = std::f64::consts::FRAC_PI_4 * f64::from(k);
        for up in [0.0, std::f64::consts::FRAC_PI_4] {
            out.push(Vec3::new(az.cos() * up.cos(), up.sin(), az.sin() * up.cos()));
        }
    }
    out
}

/// The study's icosahedron's twelve vertices scaled by `semi` (the cyclic permutations of `(+-1, +-phi, 0)`,
/// normalised, as three.js's `IcosahedronGeometry(1, 0)`).
fn icosahedron(semi: [f64; 3]) -> Vec<Vec3> {
    let (long, short) = (ico_long(), ico_short());
    let mut out = Vec::new();
    for a in [-short, short] {
        for b in [-long, long] {
            for v in [[a, b, 0.0], [0.0, a, b], [b, 0.0, a]] {
                out.push(Vec3::new(v[0] * semi[0], v[1] * semi[1], v[2] * semi[2]));
            }
        }
    }
    out
}

#[test]
fn every_row_goes_through_the_row_writer() {
    let out = planting(&tower(), &place(), &element_of).unwrap();
    let mut w = ElementWriter::new(RowsElement::of("towers", "test", "planting").unwrap());
    let mut n = 0;
    for row in out.rows.values().flatten() {
        row.part.write(&mut w, 0, "", Ref::None).unwrap();
        n += 1;
    }
    let shipped = w.finish().parts;
    assert_eq!(shipped.len(), n);
    for shape in [Shape::Ball, Shape::Cyl, Shape::Box] {
        assert!(shipped.iter().any(|p| p.shape == shape), "{shape:?}");
    }
}

#[test]
fn rows_are_the_placed_pieces_with_their_finishes_and_flags() {
    let (t, place) = (tower(), place());
    let out = planting(&t, &place, &element_of).unwrap();
    let all = plants(&t).unwrap();
    let stems = out
        .rows
        .values()
        .filter(|rows| rows.iter().all(|r| is_stem(&t, r)))
        .count();
    assert_eq!(out.rows.len() - stems, all.len());
    for p in &all {
        let rows = &out.rows[&element_of(&p.masses[0].tag)];
        let ps = pieces(p).unwrap();
        assert_eq!(rows.len(), ps.len());
        for (row, piece) in rows.iter().zip(&ps) {
            let key = finish_key(piece.role, piece.mass.mat).unwrap();
            assert_eq!(row.part.finish.to_string(), key);
            let collide = piece.role == Role::Trunk || (piece.role == Role::Mass && p.kind == PlantKind::Rock);
            assert_eq!(row.flags.collide, collide, "{:?} {:?}", p.kind, piece.role);
            assert!(row.flags.shadow && !row.flags.seat && row.name.is_none());
            assert_eq!(row.part.tag, piece.mass.tag);
            assert!((row.part.centre - place.point(piece.centre.to_array())).length() < TOL);
            let (_, axes, half) = frame(row);
            for i in 0..3 {
                assert!((half[i] * 2.0 - piece.size[i]).abs() < TOL);
                if piece.shape != Shape::Ball {
                    assert!((axes[i] - place.vector(piece.axes[i].to_array())).length() < TOL);
                }
            }
        }
    }
}

#[test]
fn the_finishes_are_the_plans_keys() {
    let want = [
        (Mat::Green, "K:SeoulTowers.TowerLeaf"),
        (Mat::Pine, "K:SeoulTowers.TowerPine"),
        (Mat::Maple, "K:SeoulTowers.TowerMaple"),
        (Mat::Bamboo, "K:SeoulTowers.TowerBamboo"),
        (Mat::Azalea, "K:SeoulTowers.TowerAzalea"),
        (Mat::Rock, "K:SeoulTowers.TowerRock"),
        (Mat::Canopy, "K:SeoulTowers.TowerCanopy"),
    ];
    for (mat, key) in want {
        assert_eq!(finish_key(Role::Mass, mat), Some(key));
    }
    assert_eq!(finish_key(Role::Trunk, Mat::Green), Some("K:SeoulTowers.TowerTrunk"));
    assert_eq!(finish_key(Role::Limb, Mat::Pine), Some("K:SeoulTowers.TowerTrunk"));
    assert_eq!(finish_key(Role::Rib, Mat::Canopy), Some("K:SeoulTowers.TowerSteel"));
    assert_eq!(finish_key(Role::Mass, Mat::Stone), None);
}

#[test]
fn a_blob_no_plant_takes_is_an_error() {
    let unmapped = |t: &Tower| matches!(plants(t), Err(FacadeError::Lower(LowerError::Unmapped { .. })));
    let lone_green = {
        let mut t = Tower::new();
        blob(
            &mut t,
            Mat::Green,
            tag(Builder::Park, Helper::Inline, 1, 0),
            [0.0, 0.0, 0.0, 1.0, 1.0, 1.0],
        );
        t
    };
    assert!(
        unmapped(&lone_green),
        "a park green blob whose site draws no coloured plant"
    );
    let bare_pad = {
        let mut t = Tower::new();
        blob(
            &mut t,
            Mat::Pine,
            tag(Builder::Park, Helper::Inline, 1224, 0),
            [0.0, 0.0, 0.0, 3.0, 1.17, 3.0],
        );
        t
    };
    assert!(unmapped(&bare_pad), "a pad with no trunk");
    let loose = {
        let mut t = Tower::new();
        blob(
            &mut t,
            Mat::Green,
            tag(Builder::Gust, Helper::Inline, 1, 0),
            [0.0, 0.0, 0.0, 1.0, 1.0, 1.0],
        );
        t
    };
    assert!(unmapped(&loose), "a green blob not drawn by tree()");
    let oval = {
        let mut t = Tower::new();
        blob(
            &mut t,
            Mat::Green,
            tag(Builder::Gust, Helper::Tree, 1, 0),
            [0.0, 0.0, 0.0, 2.0, 2.3, 3.0],
        );
        t
    };
    let plant = plants(&oval).unwrap();
    assert!(
        matches!(pieces(&plant[0]), Err(FacadeError::Lower(LowerError::Unmapped { .. }))),
        "a tree not round across the ground"
    );
}

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Planting against made rows (`planting_against`): under the first Ball, Cylinder and Block of the test tower's
/// planting, a slab of another finish whose top lies in the part's top over the part's plan, as a lawn's top or a
/// band's face does. After the set-back no planting part shares a face plane with a slab or with another planting part
/// of another look, and every Ball and Cylinder keeps its shape (a Ball its three sizes equal, a Cylinder its two
/// across). Catches a planting face left in another finish's plane, or a round part stepped out of its shape.
#[test]
fn planting_steps_back_from_the_planes_of_other_finishes() {
    use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar};
    use seoul_facades::checks::row_solid;
    use seoul_facades::game::planting::planting_against;
    use seoul_facades::lower::{Coplanar, PartRow};

    let kit = kit::Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &seoul_core::finishes::FinishKey| looks.look(key);
    let (v, _) = Coplanar::read(&kit).unwrap();
    let (t, place) = (tower(), place());
    let flat = planting(&t, &place, &element_of).unwrap();
    let mut slabs: Vec<PartRow> = Vec::new();
    for shape in [Shape::Ball, Shape::Cyl, Shape::Box] {
        let r = flat.rows.values().flatten().find(|r| r.part.shape == shape).unwrap();
        let b = row_solid(&r.part).unwrap().polyhedron().unwrap().aabb().unwrap();
        let (lo, hi) = (b.min(), b.max());
        let reach = (hi - lo).length();
        slabs.push(PartRow {
            shape: Shape::Box,
            centre: Vec3::new((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, hi.z - reach / 2.0),
            size: Vec3::new(reach * 2.0, reach * 2.0, reach),
            angles: [0.0; 3],
            finish: seoul_core::finishes::FinishKey::parse("P:Hood").unwrap(),
            tag: r.part.tag,
        });
    }
    let fixed: Vec<&PartRow> = slabs.iter().collect();
    let planted = planting_against(&t, &place, &element_of, &fixed, v).unwrap();
    let slab_id = ElementId::new(TowerKey::SkyGate, ElementKind::Park, u32::MAX, 0, 0);
    let owned: Vec<(ElementId, Vec<PartRow>)> = planted
        .rows
        .iter()
        .map(|(id, rows)| (*id, rows.iter().map(|r| r.part.clone()).collect()))
        .chain([(slab_id, slabs.clone())])
        .collect();
    let rows: Vec<(ElementId, &[PartRow])> = owned.iter().map(|(id, r)| (*id, r.as_slice())).collect();
    let failed: Vec<_> = coplanar(&rows, v.tol, &look, COUNT_TEXTURED_SAME_FINISH)
        .unwrap()
        .into_iter()
        .filter(|o| !o.passed)
        .collect();
    assert!(failed.is_empty(), "{failed:?}");
    for r in planted.rows.values().flatten() {
        let s = r.part.size;
        match r.part.shape {
            Shape::Ball => assert!((s.x - s.y).abs() < TOL && (s.y - s.z).abs() < TOL, "{s:?}"),
            Shape::Cyl => assert!((s.y - s.z).abs() < TOL, "{s:?}"),
            _ => {}
        }
    }
}
