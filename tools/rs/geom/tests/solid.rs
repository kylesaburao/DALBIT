//! The solid kinds: corners, supports and bounds by hand, the hull from points, the cylinder's stand-in holding the
//! cylinder, inflation never smaller than the clearance on any direction, and triangles as wedges.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::{FRAC_1_SQRT_2, PI, SQRT_2};

use geom::solid::hull::HULL_MAX_POINTS;
use geom::solid::triangle::{right_triangle, triangle};
use geom::solid::{Ball, Block, CYLINDER_FACETS, Capsule, ConvexHull, Cylinder, Prism, Wedge};
use geom::{Frame, GeomError, RowAngles, Solid, Vec2, Vec3};

const EPS: f64 = 1e-9;

fn at(x: f64, y: f64, z: f64) -> Frame {
    Frame::IDENTITY.moved_to(Vec3::new(x, y, z))
}

fn turned(yaw: f64, pitch: f64, roll: f64) -> Frame {
    Frame::from_row(Vec3::new(1.0, -2.0, 3.0), RowAngles { yaw, pitch, roll })
}

/// Unit directions spread over the sphere (a fixed spiral), for property tests.
fn directions() -> Vec<Vec3> {
    const COUNT: usize = 200;
    (0..COUNT)
        .map(|k| {
            let z = 1.0 - 2.0 * (k as f64 + 0.5) / COUNT as f64;
            let a = k as f64 * PI * (3.0 - 5f64.sqrt());
            let r = (1.0 - z * z).sqrt();
            Vec3::new(r * a.cos(), r * a.sin(), z)
        })
        .collect()
}

fn unit_cube_points() -> Vec<Vec3> {
    (0..8)
        .map(|i| Vec3::new((i & 1) as f64, ((i >> 1) & 1) as f64, ((i >> 2) & 1) as f64))
        .collect()
}

#[test]
fn block_support_and_bounds() {
    let b = Block::new(at(1.0, 2.0, 3.0), Vec3::new(4.0, 2.0, 6.0)).unwrap();
    assert_eq!(b.support(Vec3::new(1.0, -1.0, 1.0)), Vec3::new(3.0, 1.0, 6.0));
    let aabb = b.aabb().unwrap();
    assert_eq!(
        (aabb.min(), aabb.max()),
        (Vec3::new(-1.0, 1.0, 0.0), Vec3::new(3.0, 3.0, 6.0))
    );
    // A 2-stud cube at yaw 45 reaches sqrt(2) on plan x and y.
    let cube = Block::new(
        Frame::from_row(
            Vec3::ZERO,
            RowAngles {
                yaw: 45.0,
                ..RowAngles::default()
            },
        ),
        Vec3::new(2.0, 2.0, 2.0),
    )
    .unwrap();
    let a = cube.aabb().unwrap();
    assert!((a.max().x - SQRT_2).abs() < EPS && (a.max().y - SQRT_2).abs() < EPS && (a.max().z - 1.0).abs() < EPS);
    assert!(Block::new(Frame::IDENTITY, Vec3::new(1.0, 0.0, 1.0)).is_err());
    assert!(Block::new(Frame::IDENTITY, Vec3::new(1.0, f64::NAN, 1.0)).is_err());
}

#[test]
fn block_and_wedge_polyhedra() {
    let b = Block::new(turned(20.0, 10.0, 5.0), Vec3::new(3.0, 2.0, 1.0))
        .unwrap()
        .polyhedron()
        .unwrap();
    assert_eq!((b.vertices().len(), b.faces().len(), b.edges().len()), (8, 6, 12));
    assert_eq!((b.face_axes().len(), b.edge_directions().len()), (3, 3));
    for f in b.faces() {
        // Every corner lies on or behind every face plane.
        assert!(b.vertices().iter().all(|v| f.normal.dot(*v) <= f.offset + EPS));
    }
    let w = Wedge::new(Frame::IDENTITY, Vec3::new(2.0, 2.0, 2.0))
        .unwrap()
        .polyhedron()
        .unwrap();
    assert_eq!((w.vertices().len(), w.faces().len(), w.edges().len()), (6, 5, 9));
    // The slope's outward normal is (0, 1, 1) / sqrt(2): it falls from the full-height face at v = -1 to the bottom
    // edge at v = +1.
    let slope = Vec3::new(0.0, FRAC_1_SQRT_2, FRAC_1_SQRT_2);
    assert!(
        w.faces()
            .iter()
            .any(|f| f.normal.distance(slope) < EPS && f.offset.abs() < EPS)
    );
    assert_eq!(w.edge_directions().len(), 4);
}

#[test]
fn hull_from_points() {
    let mut pts = unit_cube_points();
    pts.push(Vec3::new(0.5, 0.5, 0.5));
    pts.push(Vec3::new(0.5, 0.5, 1.0)); // on the top face: kept on it, no new face
    pts.push(Vec3::new(1.0, 1.0, 1.0)); // a repeat
    let h = ConvexHull::from_points(&pts).unwrap();
    let p = h.polyhedron();
    assert_eq!(p.faces().len(), 6);
    assert_eq!(
        p.vertices().len(),
        9,
        "the interior point is dropped, the face point kept"
    );
    let top = p.faces().iter().find(|f| f.normal.distance(Vec3::Z) < EPS).unwrap();
    assert_eq!(top.vertices.len(), 5);
    let tetra = [Vec3::ZERO, Vec3::X, Vec3::Y, Vec3::Z];
    let t = ConvexHull::from_points(&tetra).unwrap();
    assert_eq!(t.polyhedron().faces().len(), 4);
    let flat = [Vec3::ZERO, Vec3::X, Vec3::Y, Vec3::new(1.0, 1.0, 0.0)];
    assert!(matches!(
        ConvexHull::from_points(&flat),
        Err(GeomError::Degenerate { .. })
    ));
    let many = vec![Vec3::ZERO; HULL_MAX_POINTS + 1];
    assert!(matches!(
        ConvexHull::from_points(&many),
        Err(GeomError::TooManyPoints { .. })
    ));
}

#[test]
fn cylinder_support_bounds_and_stand_in() {
    // Along plan x (local u): 4 long, radius 1.
    let c = Cylinder::new(Frame::IDENTITY, 4.0, 1.0).unwrap();
    assert!(c.support(Vec3::new(1.0, 1.0, 0.0)).distance(Vec3::new(2.0, 1.0, 0.0)) < EPS);
    assert!(
        c.support(Vec3::new(0.0, 1.0, 1.0))
            .distance(Vec3::new(2.0, FRAC_1_SQRT_2, FRAC_1_SQRT_2))
            < EPS
    );
    assert!(c.support(Vec3::new(-1.0, 0.0, 0.0)).distance(Vec3::new(-2.0, 0.0, 0.0)) < EPS);
    let a = c.aabb().unwrap();
    assert!(a.min().distance(Vec3::new(-2.0, -1.0, -1.0)) < EPS && a.max().distance(Vec3::new(2.0, 1.0, 1.0)) < EPS);
    let row = Cylinder::from_row(Frame::IDENTITY, Vec3::new(3.0, 2.0, 5.0)).unwrap();
    assert_eq!((row.length(), row.radius()), (3.0, 1.0));
    // The stand-in prism holds the cylinder: its reach is at least the cylinder's on every direction, and at most
    // radius / cos(pi / facets) across.
    let tilted = Cylinder::new(turned(30.0, 40.0, 10.0), 3.0, 0.75).unwrap();
    let poly = tilted.polyhedron().unwrap();
    assert_eq!(poly.faces().len(), CYLINDER_FACETS + 2);
    let over = 0.75 / (PI / CYLINDER_FACETS as f64).cos() - 0.75;
    for d in directions() {
        let (exact, stand_in) = (tilted.support(d).dot(d), poly.support(d).dot(d));
        assert!(stand_in >= exact - EPS && stand_in <= exact + over + EPS);
    }
}

#[test]
fn prism_shape_and_errors() {
    let cw = [
        Vec2::new(0.0, 0.0),
        Vec2::new(0.0, 2.0),
        Vec2::new(2.0, 2.0),
        Vec2::new(2.0, 0.0),
    ];
    let p = Prism::new(&cw, 1.0, 3.0).unwrap();
    assert_eq!(
        p.polygon().first(),
        Some(&Vec2::new(2.0, 0.0)),
        "stored counter-clockwise"
    );
    assert_eq!(p.support(Vec3::new(1.0, 1.0, -1.0)), Vec3::new(2.0, 2.0, 1.0));
    let poly = p.polyhedron().unwrap();
    assert_eq!((poly.vertices().len(), poly.faces().len()), (8, 6));
    let dart = [
        Vec2::new(0.0, 0.0),
        Vec2::new(2.0, 1.0),
        Vec2::new(0.0, 2.0),
        Vec2::new(1.0, 1.0),
    ];
    assert!(matches!(Prism::new(&dart, 0.0, 1.0), Err(GeomError::NotConvex)));
    let star: Vec<Vec2> = (0..5)
        .map(|k| f64::from(k) * 4.0 * PI / 5.0)
        .map(|a| Vec2::new(a.cos(), a.sin()))
        .collect();
    assert!(matches!(Prism::new(&star, 0.0, 1.0), Err(GeomError::NotConvex)));
    assert!(Prism::new(&cw, 3.0, 3.0).is_err());
    assert!(Prism::new(&cw[..2], 0.0, 1.0).is_err());
}

#[test]
fn prism_inflates_by_mitre() {
    let square = [
        Vec2::new(0.0, 0.0),
        Vec2::new(2.0, 0.0),
        Vec2::new(2.0, 2.0),
        Vec2::new(0.0, 2.0),
    ];
    let p = Prism::new(&square, 0.0, 1.0).unwrap().inflate(0.5).unwrap();
    assert_eq!(p.z_range(), (-0.5, 1.5));
    for (q, want) in p
        .polygon()
        .iter()
        .zip([(-0.5, -0.5), (2.5, -0.5), (2.5, 2.5), (-0.5, 2.5)])
    {
        assert!((q.x - want.0).abs() < EPS && (q.y - want.1).abs() < EPS, "{q:?}");
    }
}

/// Every kind, turned and placed off the origin.
fn every_kind() -> Vec<Solid> {
    let tri = [Vec2::new(0.0, 0.0), Vec2::new(3.0, 0.5), Vec2::new(0.5, 2.0)];
    vec![
        Solid::Block(Block::new(turned(25.0, 15.0, -40.0), Vec3::new(3.0, 1.0, 2.0)).unwrap()),
        Solid::Wedge(Wedge::new(turned(-60.0, 35.0, 20.0), Vec3::new(2.0, 3.0, 1.5)).unwrap()),
        Solid::Cylinder(Cylinder::new(turned(10.0, 50.0, 0.0), 2.5, 0.6).unwrap()),
        Solid::Ball(Ball::new(Vec3::new(1.0, 2.0, 3.0), 0.8).unwrap()),
        Solid::Hull(
            ConvexHull::from_points(&[
                Vec3::ZERO,
                Vec3::new(2.0, 0.0, 0.2),
                Vec3::new(0.3, 1.5, 0.0),
                Vec3::new(0.5, 0.4, 1.7),
                Vec3::new(1.0, 1.0, 1.0),
            ])
            .unwrap(),
        ),
        Solid::Prism(Prism::new(&tri, -1.0, 0.5).unwrap()),
        Solid::Capsule(Capsule::new(Vec3::new(-1.0, 0.0, 2.0), Vec3::new(2.0, 1.0, 0.0), 0.4).unwrap()),
    ]
}

#[test]
fn inflation_is_never_smaller_than_the_clearance() {
    const CLEARANCE: f64 = 0.35;
    for s in every_kind() {
        let grown = s.inflate(CLEARANCE).unwrap();
        for d in directions() {
            let (before, after) = (s.support(d).dot(d), grown.support(d).dot(d));
            assert!(
                after >= before + CLEARANCE - EPS,
                "{s:?} along {d:?}: {before} -> {after}"
            );
            if matches!(s, Solid::Ball(_) | Solid::Capsule(_)) {
                assert!(
                    (after - before - CLEARANCE).abs() < EPS,
                    "a ball or capsule grows exactly"
                );
            }
        }
        assert!(matches!(s.inflate(-0.1), Err(GeomError::InvalidValue { .. })));
    }
}

#[test]
fn bounds_hold_every_support_point() {
    for s in every_kind() {
        let a = s.aabb().unwrap().expand(EPS).unwrap();
        let held = s.bounding_polyhedron().unwrap();
        for d in directions() {
            assert!(a.contains_point(s.support(d)), "{s:?}");
            assert!(held.support(d).dot(d) >= s.support(d).dot(d) - EPS, "{s:?}");
        }
        assert_eq!(s.polyhedron().is_ok(), !matches!(s, Solid::Ball(_) | Solid::Capsule(_)));
    }
}

#[test]
fn right_triangle_as_one_wedge() {
    let (corner, a, b) = (
        Vec3::new(1.0, 1.0, 0.0),
        Vec3::new(1.0, 1.0, 3.0),
        Vec3::new(5.0, 1.0, 0.0),
    );
    let w = right_triangle(corner, a, b, 0.2, None).unwrap();
    assert!((w.size() - Vec3::new(0.2, 4.0, 3.0)).length() < EPS);
    // Centred on the triangle's plane (y = 1): its corners are corner, a and b, each 0.1 either side.
    let corners = w.corners();
    for p in [corner, a, b] {
        for side in [-0.1, 0.1] {
            assert!(
                corners.iter().any(|q| q.distance(p + Vec3::Y * side) < EPS),
                "{p:?} {side}"
            );
        }
    }
    // With an inside point the slab lies on its side, one face on the plane.
    let inside = right_triangle(corner, a, b, 0.2, Some(Vec3::new(0.0, 5.0, 0.0))).unwrap();
    assert!(inside.corners().iter().all(|q| q.y >= 1.0 - EPS && q.y <= 1.2 + EPS));
    assert!(
        right_triangle(corner, a, Vec3::new(5.0, 1.0, 1.0), 0.2, None).is_err(),
        "legs not square"
    );
    assert!(
        right_triangle(corner, corner + Vec3::Z * 0.001, b, 0.2, None).is_err(),
        "a leg under MIN_LEG"
    );
}

#[test]
fn triangle_as_two_wedges() {
    // Longest side a-b on the ground; the apex c over (1, 0): the altitude's foot.
    let (a, b, c) = (Vec3::ZERO, Vec3::new(4.0, 0.0, 0.0), Vec3::new(1.0, 0.0, 2.0));
    let [p, q] = triangle(a, b, c, 0.1, None).unwrap();
    let foot = Vec3::new(1.0, 0.0, 0.0);
    let mid = |w: &Wedge| w.corners().iter().fold(Vec3::ZERO, |s, x| s + *x) * (1.0 / 6.0);
    let all: Vec<Vec3> = p.corners().into_iter().chain(q.corners()).collect();
    for x in [a, b, c, foot] {
        assert!(all.iter().any(|y| y.distance(x + Vec3::Y * 0.05) < EPS), "{x:?}");
    }
    // The apex c faces the longest side a-b; its two ends follow it round (a, then b), as the Python's `for end in
    // (b, c)` after it renames them.
    assert!(
        (p.size().y - 1.0).abs() < EPS && (q.size().y - 3.0).abs() < EPS,
        "halves to a, then b"
    );
    assert!(mid(&p).x < 1.0 && mid(&q).x > 1.0);
    assert!(
        triangle(a, b, Vec3::new(2.0, 0.0, 0.001), 0.1, None).is_err(),
        "degenerate"
    );
}
