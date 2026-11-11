//! The point of a simplex (1 to 4 points of the Minkowski difference) nearest the origin, with its barycentric weights
//! and the smallest sub-simplex holding it (Ericson, Real-Time Collision Detection, 5.1).

use crate::vec::Vec3;

/// A tetrahedron face this flat, relative to its edge lengths, can't tell its sides apart: it is tested as if the
/// origin were outside it.
const FLAT_EPS: f64 = 1e-12;

/// A point of the Minkowski difference `a - b` with the two support points it came from.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Vertex {
    /// `a - b`.
    pub w: Vec3,
    /// The point of solid a.
    pub a: Vec3,
    /// The point of solid b.
    pub b: Vec3,
}

/// The nearest point and the sub-simplex holding it, each vertex with its weight (the weights add to 1). `inside`
/// when the simplex is a tetrahedron holding the origin.
#[derive(Clone, Debug)]
pub(crate) struct Nearest {
    pub point: Vec3,
    pub simplex: Vec<(Vertex, f64)>,
    pub inside: bool,
}

impl Nearest {
    fn of(simplex: Vec<(Vertex, f64)>) -> Self {
        let point = simplex.iter().fold(Vec3::ZERO, |s, (v, t)| s + v.w * *t);
        Self {
            point,
            simplex,
            inside: false,
        }
    }
}

/// The point of the simplex's hull nearest the origin.
pub(crate) fn nearest(simplex: &[Vertex]) -> Nearest {
    match simplex {
        [a] => Nearest::of(vec![(*a, 1.0)]),
        [a, b] => segment(*a, *b),
        [a, b, c] => triangle(*a, *b, *c),
        [a, b, c, d] => tetrahedron(*a, *b, *c, *d),
        _ => Nearest {
            point: Vec3::ZERO,
            simplex: Vec::new(),
            inside: false,
        },
    }
}

fn segment(a: Vertex, b: Vertex) -> Nearest {
    let ab = b.w - a.w;
    let ll = ab.length_squared();
    let t = if ll > 0.0 { -a.w.dot(ab) / ll } else { 0.0 };
    if t <= 0.0 {
        Nearest::of(vec![(a, 1.0)])
    } else if t >= 1.0 {
        Nearest::of(vec![(b, 1.0)])
    } else {
        Nearest::of(vec![(a, 1.0 - t), (b, t)])
    }
}

/// Ericson's `ClosestPtPointTriangle` for the origin; a triangle with no area takes its nearest edge.
fn triangle(a: Vertex, b: Vertex, c: Vertex) -> Nearest {
    let (ab, ac) = (b.w - a.w, c.w - a.w);
    let (d1, d2) = (ab.dot(-a.w), ac.dot(-a.w));
    if d1 <= 0.0 && d2 <= 0.0 {
        return Nearest::of(vec![(a, 1.0)]);
    }
    let (d3, d4) = (ab.dot(-b.w), ac.dot(-b.w));
    if d3 >= 0.0 && d4 <= d3 {
        return Nearest::of(vec![(b, 1.0)]);
    }
    let vc = d1 * d4 - d3 * d2;
    if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 {
        let t = d1 / (d1 - d3);
        return Nearest::of(vec![(a, 1.0 - t), (b, t)]);
    }
    let (d5, d6) = (ab.dot(-c.w), ac.dot(-c.w));
    if d6 >= 0.0 && d5 <= d6 {
        return Nearest::of(vec![(c, 1.0)]);
    }
    let vb = d5 * d2 - d1 * d6;
    if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 {
        let t = d2 / (d2 - d6);
        return Nearest::of(vec![(a, 1.0 - t), (c, t)]);
    }
    let va = d3 * d6 - d5 * d4;
    if va <= 0.0 && d4 - d3 >= 0.0 && d5 - d6 >= 0.0 {
        let t = (d4 - d3) / ((d4 - d3) + (d5 - d6));
        return Nearest::of(vec![(b, 1.0 - t), (c, t)]);
    }
    let sum = va + vb + vc;
    if sum.is_nan() || sum <= 0.0 {
        return [segment(a, b), segment(a, c), segment(b, c)]
            .into_iter()
            .fold(None, |best: Option<Nearest>, n| match best {
                Some(m) if m.point.length_squared() <= n.point.length_squared() => Some(m),
                _ => Some(n),
            })
            .unwrap_or_else(|| Nearest::of(vec![(a, 1.0)]));
    }
    let (v, w) = (vb / sum, vc / sum);
    Nearest::of(vec![(a, 1.0 - v - w), (b, v), (c, w)])
}

/// Ericson's `ClosestPtPointTetrahedron` for the origin: the nearest point over the faces the origin is outside of,
/// or `inside` when there are none.
fn tetrahedron(a: Vertex, b: Vertex, c: Vertex, d: Vertex) -> Nearest {
    let faces = [(a, b, c, d), (a, c, d, b), (a, d, b, c), (b, d, c, a)];
    let mut best: Option<Nearest> = None;
    for (p, q, r, opposite) in faces {
        if !outside(p.w, q.w, r.w, opposite.w) {
            continue;
        }
        let n = triangle(p, q, r);
        if best
            .as_ref()
            .is_none_or(|m| n.point.length_squared() < m.point.length_squared())
        {
            best = Some(n);
        }
    }
    best.unwrap_or(Nearest {
        point: Vec3::ZERO,
        simplex: vec![(a, 1.0), (b, 0.0), (c, 0.0), (d, 0.0)],
        inside: true,
    })
}

/// Whether the origin is on the other side of plane `pqr` from `opposite` (or the plane can't tell).
fn outside(p: Vec3, q: Vec3, r: Vec3, opposite: Vec3) -> bool {
    let n = (q - p).cross(r - p);
    let sign_origin = (-p).dot(n);
    let sign_opposite = (opposite - p).dot(n);
    if sign_opposite.abs() <= FLAT_EPS * n.length() * (opposite - p).length() {
        return true;
    }
    sign_origin * sign_opposite < 0.0
}
