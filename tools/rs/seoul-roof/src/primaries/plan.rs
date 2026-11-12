//! `seoul_roof_geom.py`'s ray helpers the seats read, ported literally (their float order and tie rules): a polygon's
//! nearest crossing on a ray ([`nearest_hit`]), its side facing the root between two rays ([`near_chain`]) and where a
//! ray first meets an open chain ([`ray_point`]); and the convexity test of `seoul_roof_pieces.py` ([`convex_ccw`]).

use geom::Vec2;
use geom::pymath::{dist, isclose};
use seoul_roofshell::consts::{EPS, NEAR_TOL};
use seoul_roofshell::plane::ray_hit;
use seoul_roofshell::turn::ccw_from;

use crate::primaries::error::{PrimaryError, Result};

/// The unit plan direction at bearing `a`.
#[must_use]
pub fn bearing_dir(a: f64) -> Vec2 {
    Vec2::new(a.cos(), a.sin())
}

/// The bearing of `p` about `root`.
#[must_use]
pub fn bearing_of(root: Vec2, p: Vec2) -> f64 {
    (p.y - root.y).atan2(p.x - root.x)
}

/// The nearest positive crossing of the ray from `root` along `d` with the segments `(chain[k], chain[k + 1])`.
fn first_hit(root: Vec2, d: Vec2, sides: impl Iterator<Item = (Vec2, Vec2)>) -> Option<f64> {
    let mut best: Option<f64> = None;
    for (a, b) in sides {
        if let Some((t, _)) = ray_hit(root, d, a, b)
            && t > 0.0
            && best.is_none_or(|x| t < x)
        {
            best = Some(t);
        }
    }
    best
}

/// `nearest_hit(root, poly, a)`: how far the ray from `root` at bearing `a` runs to the polygon's boundary.
pub fn nearest_hit(root: Vec2, poly: &[Vec2], a: f64) -> Result<f64> {
    first_hit(root, bearing_dir(a), poly::polygon::sides(poly)).ok_or(PrimaryError::RayMisses {
        what: "the polygon",
        bearing: a,
    })
}

/// `near_chain(root, poly, a_right, a_left)`: the polygon's side facing `root` between the rays at `a_right` and
/// `a_left` (counter-clockwise of it): the rays' nearest crossings and every vertex between them that faces the root
/// (its nearest crossing within NEAR_TOL of it), counter-clockwise about the root.
pub fn near_chain(root: Vec2, poly: &[Vec2], a_right: f64, a_left: f64) -> Result<Vec<Vec2>> {
    let span = ccw_from(a_right, a_left);
    let mut marks: Vec<(f64, Option<Vec2>)> = Vec::new();
    for v in poly {
        let a = bearing_of(root, *v);
        let off = ccw_from(a_right, a);
        if EPS < off && off < span - EPS && isclose(nearest_hit(root, poly, a)?, dist(root, *v), NEAR_TOL) {
            marks.push((off, Some(*v)));
        }
    }
    marks.push((0.0, None));
    marks.push((span, None));
    marks.sort_by(|x, y| x.0.total_cmp(&y.0));
    marks
        .into_iter()
        .map(|(off, p)| match p {
            Some(p) => Ok(p),
            None => {
                let a = a_right + off;
                let r = nearest_hit(root, poly, a)?;
                Ok(Vec2::new(root.x + r * a.cos(), root.y + r * a.sin()))
            }
        })
        .collect()
}

/// `ray_point(root, chain, a)`: where the ray from `root` at bearing `a` first meets the open chain.
pub fn ray_point(root: Vec2, chain: &[Vec2], a: f64) -> Result<Vec2> {
    let d = bearing_dir(a);
    let t = first_hit(root, d, chain.windows(2).map(|w| (w[0], w[1]))).ok_or(PrimaryError::RayMisses {
        what: "the chain",
        bearing: a,
    })?;
    Ok(Vec2::new(root.x + t * d.x, root.y + t * d.y))
}

/// `convex_ccw(poly)`: every corner turns left or runs straight (each cross product over -EPS).
#[must_use]
pub fn convex_ccw(poly: &[Vec2]) -> bool {
    let n = poly.len();
    (0..n).all(|k| {
        let (a, b, c) = (poly[k], poly[(k + 1) % n], poly[(k + 2) % n]);
        (b - a).cross(c - b) > -EPS
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square() -> Vec<Vec2> {
        vec![
            Vec2::new(10.0, -5.0),
            Vec2::new(20.0, -5.0),
            Vec2::new(20.0, 5.0),
            Vec2::new(10.0, 5.0),
        ]
    }

    #[test]
    fn the_near_side_of_a_square() {
        let c = near_chain(Vec2::ZERO, &square(), -0.4, 0.4).unwrap();
        // The rays cross the near face at x = 10 inside its corners (0.4 < atan(0.5)), so no corner faces the root
        // between them: the two crossings alone.
        assert_eq!(c.len(), 2);
        assert!((c[0].x - 10.0).abs() < 1e-12 && (c[1].x - 10.0).abs() < 1e-12);
        let diamond = [
            Vec2::new(10.0, 0.0),
            Vec2::new(20.0, -10.0),
            Vec2::new(30.0, 0.0),
            Vec2::new(20.0, 10.0),
        ];
        let tip = near_chain(Vec2::ZERO, &diamond, -0.3, 0.3).unwrap();
        assert_eq!(tip.len(), 3);
        assert_eq!(tip[1], Vec2::new(10.0, 0.0));
        let p = ray_point(Vec2::ZERO, &c, 0.0).unwrap();
        assert!((p - Vec2::new(10.0, 0.0)).length() < 1e-12);
        assert!(nearest_hit(Vec2::ZERO, &square(), 3.0).is_err());
        assert!(convex_ccw(&square()));
    }
}
