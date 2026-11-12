//! A tower edge's band and its cuts (`seoul_roof_edges._band`, `_clip`, `_clip_segment`): the mitred quads `w` in from
//! the chain and each piece's part on the kept side of a plane.

use geom::Vec2;
use geom::pymath::dist;

use crate::edges::error::{EdgesError, Result};
use crate::edges::mouth::mitre;
use crate::edges::vecs::{left, unit2};

/// A cut plane in plan: a point on it and the normal of the side kept.
pub type CutPlane = (Vec2, Vec2);

/// `roof_pieces.convex_ccw`: no turn right past `EPS` as a cross product.
fn convex_ccw(poly: &[Vec2]) -> bool {
    let n = poly.len();
    (0..n).all(|k| {
        let (a, b, c) = (poly[k], poly[(k + 1) % n], poly[(k + 2) % n]);
        (b - a).cross(c - b) > -seoul_roofshell::consts::EPS
    })
}

/// A band's mitred quads and their inner sides.
pub type Band = (Vec<Vec<Vec2>>, Vec<[Vec2; 2]>);

/// `_band`: the band `w` in from the chain (the stage on its left): per chord the mitred quad (CCW, outer side first)
/// and its inner side.
pub fn band(outer: &[Vec2], w: f64) -> Result<Band> {
    let n = outer.len() - 1;
    let normals = outer
        .windows(2)
        .map(|p| Ok(left(unit2(p[1] - p[0], "a tower edge's chord")?)))
        .collect::<Result<Vec<_>>>()?;
    let inner: Vec<Vec2> = (0..=n)
        .map(|j| {
            let mt = if j == 0 {
                normals[0]
            } else if j == n {
                normals[n - 1]
            } else {
                mitre(&normals, j)
            };
            Vec2::new(outer[j].x + mt.x * w, outer[j].y + mt.y * w)
        })
        .collect();
    let mut quads = Vec::with_capacity(n);
    for j in 0..n {
        let q = vec![outer[j], outer[j + 1], inner[j + 1], inner[j]];
        if !convex_ccw(&q) {
            return Err(EdgesError::Folds(q[0]));
        }
        quads.push(q);
    }
    Ok((quads, (0..n).map(|j| [inner[j], inner[j + 1]]).collect()))
}

/// `_side`: a point's signed distance (times |m|) past the plane through q along m.
fn side(p: Vec2, q: Vec2, m: Vec2) -> f64 {
    (p.x - q.x) * m.x + (p.y - q.y) * m.y
}

/// `_clip`: the convex polygon's part on the kept side of the plane (Sutherland-Hodgman), corners within `JOINT_TOL`
/// of the one before dropped.
pub fn clip(poly: &[Vec2], (q, m): CutPlane, joint_tol: f64) -> Vec<Vec2> {
    let mut out = Vec::new();
    for (k, &a) in poly.iter().enumerate() {
        let b = poly[(k + 1) % poly.len()];
        let (sa, sb) = (side(a, q, m), side(b, q, m));
        if sa >= 0.0 {
            out.push(a);
        }
        if (sa >= 0.0) != (sb >= 0.0) {
            let t = sa / (sa - sb);
            out.push(Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t));
        }
    }
    let mut clean: Vec<Vec2> = Vec::with_capacity(out.len());
    for v in out {
        if clean.last().is_none_or(|&l| dist(l, v) > joint_tol) {
            clean.push(v);
        }
    }
    if clean.len() > 1 && dist(clean[0], clean[clean.len() - 1]) <= joint_tol {
        clean.pop();
    }
    clean
}

/// `_clip_segment`: the segment's part on the kept side of the plane, or none.
pub fn clip_segment(seg: Option<[Vec2; 2]>, (q, m): CutPlane) -> Option<[Vec2; 2]> {
    let [a, b] = seg?;
    let (sa, sb) = (side(a, q, m), side(b, q, m));
    if sa < 0.0 && sb < 0.0 {
        return None;
    }
    if sa >= 0.0 && sb >= 0.0 {
        return Some([a, b]);
    }
    let t = sa / (sa - sb);
    let p = Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
    Some(if sa >= 0.0 { [a, p] } else { [p, b] })
}
