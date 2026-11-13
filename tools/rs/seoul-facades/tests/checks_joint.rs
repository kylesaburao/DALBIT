//! `towers.joint-floor` and `towers.shaft-floors` (`checks::joint`) on planted floors: each passes over a whole floor
//! and fails over open air, a hole, glass, a part that doesn't collide, a strip too narrow to close it, and a floor at
//! the wrong level; a floor is a part that collides with an opaque, unglazed look (`checks::joint::is_floor`, on Kit's
//! own looks).
//!
//! `cargo test -p seoul-facades --test checks_joint`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use geom::{Vec2, Vec3};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_facades::checks::coplanar::Looks;
use seoul_facades::checks::joint::{Floor, JointData, SHAFT_STEP, is_floor, joint_floor, shaft_floors};
use seoul_facades::game::ground::check::RISER;
use seoul_facades::lower::PartRow;
use seoul_facades::lower::finish::finish;
use seoul_facades::names::{Builder, Helper, Mat};
use seoul_facades::run::lifts::LiftFact;
use seoul_facades::study::PieceTag;

/// The planted tower.
const TOWER: TowerKey = TowerKey::Gust;
/// A planted stop's floor and its shaft's car slab.
const STOP_Z: f64 = 10.0;
const CAR_SLAB: f64 = 0.5;
/// A planted floor's thickness.
const SLAB: f64 = 1.0;
/// A planted shaft: its corner and its sides (several sample steps each way).
const SHAFT_AT: [f64; 2] = [100.0, 200.0];
const SHAFT_SIDE: f64 = 4.0 * SHAFT_STEP;
/// The planted stop's floor key.
const STOP: &str = "Lobby";

/// The repo's root, from this crate.
fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A box part of `mat` from `lo` to `hi` (plan, z up).
fn part(mat: Mat, lo: [f64; 3], hi: [f64; 3]) -> PartRow {
    PartRow {
        shape: Shape::Box,
        centre: Vec3::new((lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0, (lo[2] + hi[2]) / 2.0),
        size: Vec3::new(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]),
        angles: [0.0; 3],
        finish: finish(mat, TOWER),
        tag: PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 0,
            call: 0,
        },
    }
}

/// `rows`, each a floor or not as [`is_floor`] reads it on Kit's looks, colliding.
fn floors(rows: &[PartRow]) -> Vec<Floor<'_>> {
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    rows.iter()
        .map(|row| Floor {
            row,
            floor: is_floor(true, &looks.look(&row.finish).unwrap()),
        })
        .collect()
}

/// The planted shaft's outline.
fn shaft() -> Vec<Vec2> {
    let [x, y] = SHAFT_AT;
    vec![
        Vec2::new(x, y),
        Vec2::new(x + SHAFT_SIDE, y),
        Vec2::new(x + SHAFT_SIDE, y + SHAFT_SIDE),
        Vec2::new(x, y + SHAFT_SIDE),
    ]
}

/// The planted stop: one bank, one stop, its shaft [`shaft`].
fn stop() -> (JointData, Vec<LiftFact>) {
    let data = JointData {
        shafts: vec![(STOP.to_owned(), vec![shaft()])],
        car_slab: CAR_SLAB,
        ..JointData::default()
    };
    let lift = LiftFact {
        floor: STOP.to_owned(),
        wall: None,
        role: None,
        storey: None,
        path: String::new(),
        z: STOP_Z,
        face_x: 0.0,
        inward: 1.0,
        door1_y: 0.0,
        pitch: 1.0,
        doors: 1,
        depth: 1.0,
        bay_width: 1.0,
        panel_d: 0.0,
        call_panel: [0.0; 3],
        directory: [0.0; 3],
        teleport: [0.0; 3],
        turn: None,
        pivot: None,
    };
    (data, vec![lift])
}

/// A slab of `mat` under the shaft's plan from `x0` to `x1` (across its whole other side), its top at `top`.
fn slab_x(mat: Mat, x: [f64; 2], top: f64) -> PartRow {
    let [_, y] = SHAFT_AT;
    part(mat, [x[0], y - 1.0, top - SLAB], [x[1], y + SHAFT_SIDE + 1.0, top])
}

/// Whether the planted stop passes over `rows`.
fn shaft_passes(rows: &[PartRow]) -> bool {
    let (data, lifts) = stop();
    shaft_floors(TOWER, &data, &lifts, &floors(rows)).unwrap().passed
}

#[test]
fn a_shaft_closes_only_over_a_whole_floor_at_its_level() {
    let [x, _] = SHAFT_AT;
    let whole = [x - 1.0, x + SHAFT_SIDE + 1.0];
    // The street's rule: the pit's top a car slab under the stop's floor; a study floor's top at it.
    assert!(shaft_passes(&[slab_x(Mat::Stone, whole, STOP_Z - CAR_SLAB)]), "the pit");
    assert!(
        shaft_passes(&[slab_x(Mat::Stone, whole, STOP_Z)]),
        "a floor at the stop's level"
    );
    assert!(!shaft_passes(&[]), "open air");
    assert!(!shaft_passes(&[slab_x(Mat::GlassBox, whole, STOP_Z)]), "glass");
    assert!(
        !shaft_passes(&[slab_x(Mat::Stone, [x + SHAFT_STEP, x + 2.0 * SHAFT_STEP], STOP_Z)]),
        "a strip"
    );
    let gap = [
        slab_x(Mat::Stone, [x - 1.0, x + SHAFT_STEP / 2.0], STOP_Z),
        slab_x(Mat::Stone, [x + 1.5 * SHAFT_STEP, x + SHAFT_SIDE + 1.0], STOP_Z),
    ];
    assert!(!shaft_passes(&gap), "a floor with a gap");
    assert!(
        !shaft_passes(&[slab_x(Mat::Stone, whole, STOP_Z - CAR_SLAB - SLAB)]),
        "a floor more than a car slab under"
    );
    assert!(
        !shaft_passes(&[slab_x(Mat::Stone, whole, STOP_Z + SLAB)]),
        "a floor over the stop's"
    );
}

/// A tower with no lift rows (GUST's bank retired, brief 66 step 4) has no shaft to floor: the check passes.
#[test]
fn a_tower_with_no_bank_has_no_shaft_to_floor() {
    let (data, _) = stop();
    assert!(shaft_floors(TOWER, &data, &[], &floors(&[])).unwrap().passed);
}

#[test]
fn a_part_that_doesnt_collide_or_is_seen_through_closes_no_floor() {
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let stone = looks.look(&finish(Mat::Stone, TOWER)).unwrap();
    let glass = looks.look(&finish(Mat::GlassBox, TOWER)).unwrap();
    assert!(is_floor(true, &stone));
    assert!(!is_floor(false, &stone), "decor");
    assert!(!is_floor(true, &glass), "glass");
    let (data, lifts) = stop();
    let [x, _] = SHAFT_AT;
    let rows = [slab_x(Mat::Stone, [x - 1.0, x + SHAFT_SIDE + 1.0], STOP_Z)];
    let decor: Vec<Floor<'_>> = rows.iter().map(|row| Floor { row, floor: false }).collect();
    assert!(!shaft_floors(TOWER, &data, &lifts, &decor).unwrap().passed);
}

/// The planted passage's samples: a grid over 10 by 10 studs at the street.
fn passage() -> JointData {
    let samples = (0..10)
        .flat_map(|i| (0..10).map(move |j| Vec2::new(f64::from(i) + 0.5, f64::from(j) + 0.5)))
        .collect();
    JointData {
        passage: samples,
        ..JointData::default()
    }
}

/// Whether the planted passage passes over `rows`.
fn passage_passes(rows: &[PartRow]) -> bool {
    joint_floor(TOWER, &passage(), &floors(rows)).unwrap().passed
}

#[test]
fn a_passage_floor_holds_every_sample_at_the_street() {
    let floor = |x: [f64; 2], top: f64| part(Mat::Stone, [x[0], -1.0, top - SLAB], [x[1], 11.0, top]);
    assert!(passage_passes(&[floor([-1.0, 11.0], 0.0)]), "a whole floor");
    assert!(!passage_passes(&[]), "no floor");
    assert!(
        !passage_passes(&[floor([-1.0, 4.0], 0.0), floor([6.0, 11.0], 0.0)]),
        "a hole across its width"
    );
    assert!(
        !passage_passes(&[part(Mat::GlassBox, [-1.0, -1.0, -SLAB], [11.0, 11.0, 0.0])]),
        "glass"
    );
    assert!(
        !passage_passes(&[floor([-1.0, 11.0], -2.0 * RISER)]),
        "a floor under the street"
    );
}
