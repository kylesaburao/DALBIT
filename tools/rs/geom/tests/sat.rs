//! SAT overlap with seoul_stadium_checks.solids' semantics: depth and axis by hand, touching and coplanar faces within
//! the tolerance aren't an overlap, the span-intersection depth, and least_overlap's gap.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::SQRT_2;

use geom::sat::{least_overlap, overlap, overlap_solids};
use geom::solid::{Ball, Block, Polyhedron, Wedge};
use geom::{Frame, GeomError, RowAngles, Solid, Vec3};

const EPS: f64 = 1e-9;
const TOL: f64 = 1e-3;

fn cube(x: f64, y: f64, z: f64, side: f64) -> Polyhedron {
    Block::new(
        Frame::IDENTITY.moved_to(Vec3::new(x, y, z)),
        Vec3::new(side, side, side),
    )
    .unwrap()
    .polyhedron()
    .unwrap()
}

#[test]
fn axis_aligned_overlap_depth_and_axis() {
    let o = overlap(&cube(0.0, 0.0, 0.0, 2.0), &cube(1.5, 0.2, 0.0, 2.0), TOL)
        .unwrap()
        .unwrap();
    assert!((o.depth - 0.5).abs() < EPS);
    assert!(o.axis.distance(Vec3::X) < EPS, "from a toward b");
    let back = overlap(&cube(1.5, 0.2, 0.0, 2.0), &cube(0.0, 0.0, 0.0, 2.0), TOL)
        .unwrap()
        .unwrap();
    assert!(back.axis.distance(-Vec3::X) < EPS);
}

#[test]
fn touching_and_coplanar_faces_are_not_overlaps() {
    let a = cube(0.0, 0.0, 0.0, 2.0);
    assert_eq!(
        overlap(&a, &cube(2.0, 0.5, 0.0, 2.0), TOL).unwrap(),
        None,
        "flush faces"
    );
    assert_eq!(
        overlap(&a, &cube(2.0 - 0.0005, 0.5, 0.0, 2.0), TOL).unwrap(),
        None,
        "within the tolerance"
    );
    assert!(
        overlap(&a, &cube(2.0 - 0.002, 0.5, 0.0, 2.0), TOL).unwrap().is_some(),
        "past it"
    );
    assert_eq!(overlap(&a, &cube(5.0, 0.0, 0.0, 2.0), TOL).unwrap(), None, "apart");
    assert!(overlap(&a, &a, -1.0).is_err());
}

#[test]
fn turned_cube_corner() {
    // b, turned 45 degrees, reaches x = 2.2 - sqrt(2) into a (to x = 1): the least overlap is a's +x face's.
    let b = Block::new(
        Frame::from_row(
            Vec3::new(2.2, 0.0, 0.0),
            RowAngles {
                yaw: 45.0,
                ..RowAngles::default()
            },
        ),
        Vec3::new(2.0, 2.0, 2.0),
    )
    .unwrap()
    .polyhedron()
    .unwrap();
    let o = overlap(&cube(0.0, 0.0, 0.0, 2.0), &b, TOL).unwrap().unwrap();
    assert!((o.depth - (SQRT_2 - 1.2)).abs() < EPS && o.axis.distance(Vec3::X) < EPS);
}

#[test]
fn a_box_near_a_wedge_slope() {
    // The 2-stud wedge's slope is the plane v + w = 0 (normal (0, 1, 1) / sqrt 2). A 0.5 cube centred at (0, 0.5, 0.5)
    // clears it by 0.5 sqrt 2 - 0.25 sqrt 2, though their bounding boxes overlap.
    let w = Wedge::new(Frame::IDENTITY, Vec3::new(2.0, 2.0, 2.0))
        .unwrap()
        .polyhedron()
        .unwrap();
    assert_eq!(overlap(&w, &cube(0.0, 0.5, 0.5, 0.5), TOL).unwrap(), None);
    // At (0, 0.2, 0.2) it reaches 0.1 / sqrt 2 past the slope.
    let o = overlap(&w, &cube(0.0, 0.2, 0.2, 0.5), TOL).unwrap().unwrap();
    assert!((o.depth - 0.1 / SQRT_2).abs() < EPS, "{o:?}");
    assert!(o.axis.distance(Vec3::new(0.0, 1.0, 1.0) * (1.0 / SQRT_2)) < EPS);
}

#[test]
fn depth_is_the_span_intersection() {
    // A small cube inside a big one: the Python's depth is the small one's extent, not the distance that parts them.
    let o = overlap(&cube(0.0, 0.0, 0.0, 10.0), &cube(1.0, 0.0, 0.0, 1.0), TOL)
        .unwrap()
        .unwrap();
    assert!((o.depth - 1.0).abs() < EPS);
}

#[test]
fn least_overlap_reports_the_gap() {
    // Apart by 1 on x: least_overlap gives the negative gap and no early stop.
    let o = least_overlap(&cube(0.0, 0.0, 0.0, 2.0), &cube(3.0, 0.0, 0.0, 2.0)).unwrap();
    assert!((o.depth + 1.0).abs() < EPS && o.axis.distance(Vec3::X) < EPS);
}

#[test]
fn solids_without_faces_are_an_error() {
    let ball = Solid::Ball(Ball::new(Vec3::ZERO, 1.0).unwrap());
    let block = Solid::Block(Block::new(Frame::IDENTITY, Vec3::new(1.0, 1.0, 1.0)).unwrap());
    assert!(matches!(
        overlap_solids(&ball, &block, TOL),
        Err(GeomError::NotPolyhedral { .. })
    ));
    assert!(overlap_solids(&block, &block, TOL).unwrap().is_some());
}
