//! Vectors and axis-aligned boxes: products, lengths, normalising and the box operations, against hand values.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Aabb3, GeomError, Vec2, Vec3};

const EPS: f64 = 1e-12;

#[test]
fn vec3_products_and_lengths() {
    let (a, b) = (Vec3::new(1.0, 2.0, 3.0), Vec3::new(4.0, -5.0, 6.0));
    assert_eq!(a.dot(b), 12.0);
    assert_eq!(a.cross(b), Vec3::new(27.0, 6.0, -13.0));
    assert_eq!(Vec3::X.cross(Vec3::Y), Vec3::Z);
    assert_eq!(Vec3::new(3.0, 4.0, 12.0).length(), 13.0);
    assert_eq!(a + b, Vec3::new(5.0, -3.0, 9.0));
    assert_eq!(a - b, Vec3::new(-3.0, 7.0, -3.0));
    assert_eq!(-a * 2.0, Vec3::new(-2.0, -4.0, -6.0));
    assert_eq!(a.lerp(b, 0.5), Vec3::new(2.5, -1.5, 4.5));
    assert_eq!(a.min(b), Vec3::new(1.0, -5.0, 3.0));
}

#[test]
fn normalise_and_its_zero_error() {
    let u = Vec3::new(0.0, 3.0, 4.0).normalise().unwrap();
    assert!((u.y - 0.6).abs() < EPS && (u.z - 0.8).abs() < EPS);
    assert!(matches!(Vec3::ZERO.normalise(), Err(GeomError::ZeroLength { .. })));
    assert!(Vec3::new(f64::NAN, 0.0, 0.0).normalise().is_err());
    assert!(Vec2::ZERO.normalise().is_err());
    assert_eq!(Vec2::new(3.0, 4.0).normalise().unwrap(), Vec2::new(0.6, 0.8));
}

#[test]
fn vec2_cross_and_perp() {
    assert_eq!(Vec2::new(1.0, 0.0).cross(Vec2::new(0.0, 1.0)), 1.0);
    assert_eq!(Vec2::new(1.0, 0.0).perp(), Vec2::new(0.0, 1.0));
    assert_eq!(Vec2::new(1.0, 2.0).dot(Vec2::new(3.0, 4.0)), 11.0);
}

#[test]
fn aabb_operations() {
    let a = Aabb3::new(Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0)).unwrap();
    let b = Aabb3::new(Vec3::new(2.0, 1.0, 1.0), Vec3::new(3.0, 4.0, 5.0)).unwrap();
    let c = Aabb3::new(Vec3::new(2.5, 0.0, 0.0), Vec3::new(3.0, 1.0, 1.0)).unwrap();
    assert!(a.intersects(&b) && b.intersects(&a), "touching faces intersect");
    assert!(!a.intersects(&c));
    assert_eq!(a.union(&c), Aabb3::new(Vec3::ZERO, Vec3::new(3.0, 2.0, 2.0)).unwrap());
    assert!(a.contains(&Aabb3::new(Vec3::new(0.5, 0.5, 0.5), Vec3::new(2.0, 1.0, 1.0)).unwrap()));
    assert!(!a.contains(&b));
    assert!(a.contains_point(Vec3::new(2.0, 0.0, 1.0)));
    assert_eq!(a.volume(), 8.0);
    assert_eq!(b.volume(), 12.0);
    let grown = a.expand(0.5).unwrap();
    assert_eq!(
        (grown.min(), grown.max()),
        (Vec3::new(-0.5, -0.5, -0.5), Vec3::new(2.5, 2.5, 2.5))
    );
    assert_eq!(grown.volume(), 27.0);
    assert!(matches!(a.expand(-1.5), Err(GeomError::InvertedAabb)));
    assert!(a.expand(f64::INFINITY).is_err());
    assert!(matches!(Aabb3::new(Vec3::X, Vec3::ZERO), Err(GeomError::InvertedAabb)));
    let pts = [Vec3::new(1.0, -1.0, 0.0), Vec3::new(-2.0, 3.0, 1.0)];
    assert_eq!(Aabb3::from_points(&pts).unwrap().size(), Vec3::new(3.0, 4.0, 1.0));
    assert!(Aabb3::from_points(&[]).is_err());
}
