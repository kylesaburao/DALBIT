//! A convex solid swept along a straight line against a convex keep-out, exactly (rule A3's exit): the set of `s`
//! where `moving + s d` overlaps `fixed` is an interval, the line's crossing of the Minkowski difference of the two.
//! That difference is bounded by planes whose normals are the two solids' face normals and the cross products of
//! their edge directions, so on each such axis the moving solid's span, which shifts by `s (d . n)`, must meet the
//! fixed one's, and the interval is the intersection of the ranges every axis allows. Touching isn't overlapping (the
//! Python's `d < clear`), so an interval of zero length is none. A cylinder, ball or capsule keep-out is swept as its
//! bounding polyhedron (`geom::Prepared`), which holds it.

use geom::Vec3;
use geom::prepared::Prepared;
use geom::solid::polyhedron::AXIS_EPS;

/// The open interval of `s` where `moving + s d` overlaps `fixed`, or `None` when they never overlap.
#[must_use]
pub fn swept_overlap(moving: &Prepared, d: Vec3, fixed: &Prepared) -> Option<(f64, f64)> {
    let mut lo = f64::NEG_INFINITY;
    let mut hi = f64::INFINITY;
    let mut axes: Vec<Vec3> = moving.face_axes().to_vec();
    axes.extend_from_slice(fixed.face_axes());
    for &a in moving.edge_directions() {
        for &b in fixed.edge_directions() {
            let n = a.cross(b);
            if n.length() > AXIS_EPS {
                axes.push(n);
            }
        }
    }
    for n in axes {
        let (pmin, pmax) = moving.span(n);
        let (kmin, kmax) = fixed.span(n);
        let (from, to) = (kmin - pmax, kmax - pmin);
        let dn = d.dot(n);
        if dn == 0.0 {
            if from >= 0.0 || to <= 0.0 {
                return None;
            }
            continue;
        }
        let (a, b) = (from / dn, to / dn);
        lo = lo.max(a.min(b));
        hi = hi.min(a.max(b));
        if lo >= hi {
            return None;
        }
    }
    Some((lo, hi))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use geom::solid::prism::Prism;
    use geom::{Solid, Vec2};

    fn square(x: f64, y: f64, half: f64, z0: f64, z1: f64) -> Prepared {
        let poly = [
            Vec2::new(x - half, y - half),
            Vec2::new(x + half, y - half),
            Vec2::new(x + half, y + half),
            Vec2::new(x - half, y + half),
        ];
        Prepared::new(&Solid::Prism(Prism::new(&poly, z0, z1).unwrap())).unwrap()
    }

    #[test]
    fn a_unit_square_crosses_a_wall_between_its_faces() {
        let moving = square(0.0, 0.0, 0.5, 0.0, 1.0);
        let wall = square(10.0, 0.0, 1.0, -5.0, 5.0);
        let (lo, hi) = swept_overlap(&moving, Vec3::new(20.0, 0.0, 0.0), &wall).unwrap();
        assert!((lo - 8.5 / 20.0).abs() < 1e-12 && (hi - 11.5 / 20.0).abs() < 1e-12);
    }

    #[test]
    fn a_rising_path_passes_under_a_high_wall() {
        let moving = square(0.0, 0.0, 0.5, 0.0, 1.0);
        let wall = square(10.0, 0.0, 1.0, 5.0, 6.0);
        assert!(swept_overlap(&moving, Vec3::new(20.0, 0.0, 0.0), &wall).is_none());
        let (lo, hi) = swept_overlap(&moving, Vec3::new(20.0, 0.0, 8.0), &wall).unwrap();
        assert!(lo < hi && lo >= 0.0 && hi <= 1.0);
    }

    #[test]
    fn touching_is_no_overlap() {
        let moving = square(0.0, 0.0, 0.5, 0.0, 1.0);
        let wall = square(10.0, 1.5, 1.0, -5.0, 5.0);
        assert!(swept_overlap(&moving, Vec3::new(20.0, 0.0, 0.0), &wall).is_none());
    }
}
