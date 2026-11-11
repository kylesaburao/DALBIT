//! KitFins on a NEEDLE-like course with its fin law and a two-outline pilaster: places that hold across heights, the
//! footprints, the exposed faces, the shadows and the hull.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::Vec2;
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw, TowerStoneSpec};
use seoul_towerkit::fins::hull;
use seoul_towerkit::needle::width_at;
use seoul_towerkit::{KitFins, pushed};
use support::{area2, fixed, kit, prism, rect, spec, v};

/// Course 0 of NEEDLE (a plain square of its width about the origin), a pilaster of two outlines on its -x face up
/// to 50, and fin 1 (+y) by its law.
fn needle_like() -> TowerStoneSpec {
    let h = width_at(0.0) / 2.0;
    let pilaster = fixed(
        ProudKind::Fin,
        0.0,
        50.0,
        vec![
            rect(-h - 20.0, -100.0, -h + 5.0, -50.0),
            rect(-h - 20.0, 50.0, -h + 5.0, 100.0),
        ],
    );
    let fin = Proud {
        kind: ProudKind::Fin,
        z0: 0.0,
        z1: 144.0,
        law: ProudLaw::NeedleFin {
            centre: Vec2::ZERO,
            bearing: 0.0,
            k: 1,
        },
    };
    spec(
        vec![prism(rect(-h, -h, h, h), 0.0, 144.0)],
        vec![],
        vec![pilaster, fin],
        vec![],
    )
}

#[test]
fn places_hold_where_earlier_fins_have_topped_out() {
    let s = needle_like();
    let k = kit();
    let fins = KitFins::new(&s);
    assert_eq!(fins.places(10.0).unwrap(), vec![0, 1, 2]);
    assert_eq!(fins.places(100.0).unwrap(), vec![2]);
    assert!(fins.places(144.0).unwrap().is_empty());
    let stone = fins.stone(100.0).unwrap();
    assert_eq!(
        fins.footprint(2, 100.0).unwrap(),
        Some(pushed(&stone[0], k.set).unwrap())
    );
    assert_eq!(fins.footprint(0, 100.0).unwrap(), None);
    assert_eq!(fins.footprints(100.0).unwrap(), vec![pushed(&stone[0], k.set).unwrap()]);
}

#[test]
fn exposed_faces_are_the_fin_edges_outside_the_stone() {
    let s = needle_like();
    let fins = KitFins::new(&s);
    // A pilaster: its bottom, top and outer edges; NEEDLE's fin: its two sides and its tip, not its back.
    assert_eq!(
        fins.exposed(10.0).unwrap(),
        vec![vec![0, 2, 3], vec![0, 2, 3], vec![0, 1, 2]]
    );
    let faces = fins.faces(10.0).unwrap();
    let feet = fins.footprints(10.0).unwrap();
    assert_eq!(
        faces[2],
        vec![
            (feet[2][0], feet[2][1]),
            (feet[2][1], feet[2][2]),
            (feet[2][2], feet[2][3])
        ]
    );
    assert!(fins.exposed(144.0).unwrap().is_empty());
}

#[test]
fn shadows_hull_each_fin_over_the_heights_in_first_seen_order() {
    let s = needle_like();
    let fins = KitFins::new(&s);
    let shadows = fins.shadows(&[100.0, 10.0]).unwrap();
    // The needle fin first (it alone holds 100), then the pilaster's two outlines.
    assert_eq!(shadows.len(), 3);
    let highest = |pts: &[Vec2]| pts.iter().map(|p| p.y).fold(f64::NEG_INFINITY, f64::max);
    let feet: Vec<Vec2> = [10.0, 100.0]
        .iter()
        .flat_map(|&z| fins.footprints(z).unwrap().last().unwrap().clone())
        .collect();
    assert_eq!(highest(&shadows[0]), highest(&feet));
    for shadow in &shadows {
        assert!(area2(shadow) > 0.0);
    }
}

#[test]
fn the_hull_starts_at_the_least_point_and_runs_counter_clockwise() {
    let pts = [
        v(0.0, 10.0),
        v(10.0, 0.0),
        v(5.0, 5.0),
        v(0.0, 0.0),
        v(10.0, 10.0),
        v(10.0, 0.0),
    ];
    assert_eq!(hull(&pts), vec![v(0.0, 0.0), v(10.0, 0.0), v(10.0, 10.0), v(0.0, 10.0)]);
    assert_eq!(
        hull(&[v(1.0, 0.0), v(0.0, 0.0), v(1.0, 0.0)]),
        vec![v(0.0, 0.0), v(1.0, 0.0)]
    );
}
