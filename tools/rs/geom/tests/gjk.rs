//! GJK distances against analytic cases (boxes axis-aligned and turned, a ball, a capsule and a cylinder to a box),
//! nearest points, and penetration when solids overlap or touch.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::SQRT_2;

use geom::gjk::{Proximity, distance, proximity};
use geom::solid::{Ball, Block, Capsule, ConvexHull, Cylinder, Prism, Wedge};
use geom::{Frame, RowAngles, Solid, Vec2, Vec3};

const EPS: f64 = 1e-9;

fn block(x: f64, y: f64, z: f64, angles: RowAngles, size: f64) -> Solid {
    Solid::Block(Block::new(Frame::from_row(Vec3::new(x, y, z), angles), Vec3::new(size, size, size)).unwrap())
}

/// The 2-stud cube at the origin.
fn unit() -> Solid {
    block(0.0, 0.0, 0.0, RowAngles::default(), 2.0)
}

fn yaw(deg: f64) -> RowAngles {
    RowAngles {
        yaw: deg,
        ..RowAngles::default()
    }
}

fn near(a: f64, b: f64) -> bool {
    (a - b).abs() < EPS
}

#[test]
fn axis_aligned_boxes() {
    let p = proximity(&unit(), &block(5.0, 0.5, 0.0, RowAngles::default(), 2.0)).unwrap();
    let Proximity::Apart(s) = p else { panic!("{p:?}") };
    assert!(near(s.distance, 3.0));
    assert!(near(s.point_a.x, 1.0) && near(s.point_b.x, 4.0) && near(s.point_a.distance(s.point_b), 3.0));
    // Corner to corner: (1, 1) to (3, 3) on plan.
    assert!(near(
        distance(&unit(), &block(4.0, 4.0, 0.0, RowAngles::default(), 2.0)).unwrap(),
        2.0 * SQRT_2
    ));
    assert!(near(
        distance(&unit(), &block(4.0, 4.0, 4.0, RowAngles::default(), 2.0)).unwrap(),
        2.0 * 3f64.sqrt()
    ));
}

#[test]
fn turned_boxes() {
    // Turned 45 degrees about the vertical, its edge reaches x = 4 - sqrt 2.
    assert!(near(
        distance(&unit(), &block(4.0, 0.0, 0.0, yaw(45.0), 2.0)).unwrap(),
        3.0 - SQRT_2
    ));
    // Pitched 45 degrees over a, its lowest edge is at z = 4 - sqrt 2.
    let pitched = RowAngles {
        pitch: 45.0,
        ..RowAngles::default()
    };
    assert!(near(
        distance(&unit(), &block(0.0, 0.0, 4.0, pitched, 2.0)).unwrap(),
        3.0 - SQRT_2
    ));
    // Both turned: by symmetry, 6 - 2 sqrt 2 between centres 6 apart.
    assert!(near(
        distance(
            &block(0.0, 0.0, 0.0, yaw(45.0), 2.0),
            &block(6.0, 0.0, 0.0, yaw(-45.0), 2.0)
        )
        .unwrap(),
        6.0 - 2.0 * SQRT_2
    ));
}

#[test]
fn ball_to_box() {
    let ball = |c: Vec3, r: f64| Solid::Ball(Ball::new(c, r).unwrap());
    assert!(near(
        distance(&unit(), &ball(Vec3::new(3.0, 3.0, 3.0), 1.0)).unwrap(),
        2.0 * 3f64.sqrt() - 1.0
    ));
    let p = proximity(&unit(), &ball(Vec3::new(0.2, 0.0, 5.0), 1.5)).unwrap();
    let Proximity::Apart(s) = p else { panic!("{p:?}") };
    assert!(near(s.distance, 2.5) && s.point_b.distance(Vec3::new(0.2, 0.0, 3.5)) < EPS);
    // Two balls: the centres' distance less the radii.
    assert!(near(
        distance(&ball(Vec3::ZERO, 1.0), &ball(Vec3::new(3.0, 4.0, 0.0), 2.0)).unwrap(),
        2.0
    ));
}

#[test]
fn capsule_to_box() {
    let cap = Solid::Capsule(Capsule::new(Vec3::new(3.0, 3.0, -5.0), Vec3::new(3.0, 3.0, 5.0), 0.5).unwrap());
    assert!(near(distance(&unit(), &cap).unwrap(), 2.0 * SQRT_2 - 0.5));
    // Lying over a: its segment 3 above the top face.
    let over = Solid::Capsule(Capsule::new(Vec3::new(-4.0, 0.3, 4.0), Vec3::new(4.0, 0.3, 4.0), 0.25).unwrap());
    assert!(near(distance(&unit(), &over).unwrap(), 2.75));
}

#[test]
fn cylinder_to_box() {
    let plumb = RowAngles {
        pitch: 90.0,
        ..RowAngles::default()
    };
    // Standing at (3, 3): its round side faces a's vertical edge at (1, 1); exact, not by facets.
    let side = Solid::Cylinder(Cylinder::new(Frame::from_row(Vec3::new(3.0, 3.0, 0.0), plumb), 4.0, 1.0).unwrap());
    assert!(near(distance(&unit(), &side).unwrap(), 2.0 * SQRT_2 - 1.0));
    // Along x at (5, 0, 0), 2 long: its end cap at x = 4.
    let end = Solid::Cylinder(Cylinder::new(Frame::IDENTITY.moved_to(Vec3::new(5.0, 0.0, 0.0)), 2.0, 1.0).unwrap());
    assert!(near(distance(&unit(), &end).unwrap(), 3.0));
    // Along y over a: its rim 1 above the top face.
    let over = Solid::Cylinder(Cylinder::new(Frame::from_row(Vec3::new(0.0, 0.0, 3.0), yaw(90.0)), 6.0, 1.0).unwrap());
    assert!(near(distance(&unit(), &over).unwrap(), 1.0));
}

#[test]
fn other_kinds() {
    let prism = Solid::Prism(
        Prism::new(
            &[Vec2::new(3.0, -1.0), Vec2::new(5.0, -1.0), Vec2::new(3.0, 1.0)],
            -1.0,
            1.0,
        )
        .unwrap(),
    );
    assert!(near(distance(&unit(), &prism).unwrap(), 2.0));
    let hull = Solid::Hull(
        ConvexHull::from_points(&[
            Vec3::new(0.0, 0.0, 3.0),
            Vec3::new(1.0, 0.0, 4.0),
            Vec3::new(0.0, 1.0, 4.0),
            Vec3::new(-1.0, -1.0, 4.0),
        ])
        .unwrap(),
    );
    assert!(near(distance(&unit(), &hull).unwrap(), 2.0));
    // A wedge's slope (v + w = 0 through its centre) faces a corner 2 sqrt 2 up the normal: (0, 2, 2) clears it by
    // 2 sqrt 2 - the cube's half-diagonal on that normal (sqrt 2).
    let wedge = Solid::Wedge(Wedge::new(Frame::IDENTITY, Vec3::new(2.0, 2.0, 2.0)).unwrap());
    assert!(near(
        distance(&wedge, &block(0.0, 2.0, 2.0, RowAngles::default(), 2.0)).unwrap(),
        SQRT_2
    ));
}

#[test]
fn overlap_and_touching() {
    let p = proximity(&unit(), &block(1.5, 0.0, 0.0, RowAngles::default(), 2.0)).unwrap();
    let Proximity::Overlapping(o) = p else { panic!("{p:?}") };
    assert!(near(o.depth, 0.5) && o.axis.distance(Vec3::X) < EPS && o.exact);
    let flush = proximity(&unit(), &block(2.0, 0.3, 0.0, RowAngles::default(), 2.0)).unwrap();
    let Proximity::Overlapping(t) = flush else {
        panic!("{flush:?}")
    };
    assert!(t.depth.abs() < EPS, "touching: depth 0");
    assert_eq!(
        distance(&unit(), &block(2.0, 0.3, 0.0, RowAngles::default(), 2.0)).unwrap(),
        0.0
    );
    // Balls whose centres are apart overlap exactly by the radii less that distance.
    let (a, b) = (
        Solid::Ball(Ball::new(Vec3::ZERO, 1.0).unwrap()),
        Solid::Ball(Ball::new(Vec3::new(0.0, 1.5, 0.0), 1.0).unwrap()),
    );
    let Proximity::Overlapping(o) = proximity(&a, &b).unwrap() else {
        panic!()
    };
    assert!(near(o.depth, 0.5) && o.axis.distance(Vec3::Y) < EPS && o.exact);
    // A ball whose centre is inside the box: the SAT stand-in, flagged not exact.
    let inside = Solid::Ball(Ball::new(Vec3::new(0.5, 0.0, 0.0), 0.25).unwrap());
    let Proximity::Overlapping(o) = proximity(&unit(), &inside).unwrap() else {
        panic!()
    };
    assert!(!o.exact && o.depth > 0.0);
}
