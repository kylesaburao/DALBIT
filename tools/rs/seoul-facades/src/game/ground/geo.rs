//! The ground level's plan geometry: the study's chamfered outlines and their edges (mirrors of `study::poly`'s
//! `chamfer_rect`, `edges` and `fpt`, html lines 81 to 101 and `fpt`), convex plan polygons (half-plane clip,
//! subtraction, area), and the parts the ground level is made of: a slab (an outline cut and extruded, the lowering's
//! section cut), an upright box along a plan direction and a sloped one, each as a [`PartRow`] with its finish.
//!
//! TODO(b6 stack): `study::poly`'s `Poly`, `Edge`, `chamfer_rect`, `edges` and `fpt` replace the mirrors here when the
//! stack brings wave 1 under the game layer.

use geom::{Vec2, Vec3};
use seoul_core::rows::Finish;

use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{COINCIDENT, MIN_THICKNESS};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::lower::section::cut;
use crate::lower::solid::{Plane, Solid, cuboid, extrude};
use crate::study::PieceTag;

/// Points closer than this are one point, and a polygon with less area is none.
pub const EPS: f64 = 1e-6;

/// One edge of a study outline (the study's `edges`): its start, unit direction, outward normal `(-e.z, e.x)`, length
/// and whether it is a main side (tag `m`) rather than a chamfer.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Edge {
    /// The edge's index in its outline.
    pub i: usize,
    /// Its start, study (x, z).
    pub a: [f64; 2],
    /// Its unit direction.
    pub e: [f64; 2],
    /// Its outward normal.
    pub n: [f64; 2],
    /// Its length.
    pub l: f64,
    /// A main side.
    pub main: bool,
}

impl Edge {
    /// `fpt(f, u, d)`: the study point `u` along the edge and `d` out from it.
    pub fn at(&self, u: f64, d: f64) -> [f64; 2] {
        [
            self.a[0] + self.e[0] * u + self.n[0] * d,
            self.a[1] + self.e[1] * u + self.n[1] * d,
        ]
    }
}

/// `chamferRect(w, d, share, rotDeg)` (html line 81): a `w` by `d` rectangle with its corners cut `share` of the shorter
/// side, turned `rot_deg` (`rot2`, html line 80), the main sides first of each pair (tags `m`, `c`, ...).
pub fn chamfer_rect(w: f64, d: f64, share: f64, rot_deg: f64) -> Vec<[f64; 2]> {
    let c = share * w.min(d);
    let (hw, hd) = (w / 2.0, d / 2.0);
    let (sn, cs) = rot_deg.to_radians().sin_cos();
    let pts = vec![
        [hw, hd - c],
        [hw, -hd + c],
        [hw - c, -hd],
        [-hw + c, -hd],
        [-hw, -hd + c],
        [-hw, hd - c],
        [-hw + c, hd],
        [hw - c, hd],
    ];
    pts.into_iter()
        .map(|p| [p[0] * cs - p[1] * sn, p[0] * sn + p[1] * cs])
        .collect()
}

/// `edges(poly)` of a chamfered rectangle: its main sides are the even edges.
pub fn edges(pts: &[[f64; 2]]) -> Vec<Edge> {
    let n = pts.len();
    (0..n)
        .map(|i| {
            let (a, b) = (pts[i], pts[(i + 1) % n]);
            let (dx, dz) = (b[0] - a[0], b[1] - a[1]);
            let l = dx.hypot(dz);
            let e = [dx / l, dz / l];
            Edge {
                i,
                a,
                e,
                n: [-e[1], e[0]],
                l,
                main: i % 2 == 0,
            }
        })
        .collect()
}

/// `offset(poly, d)` (html line 103) of the outline whose edges are `edges`: each corner moved to where its two edges'
/// lines `d` out (outward when positive) meet.
pub fn offset(edges: &[Edge], d: f64) -> Vec<[f64; 2]> {
    let n = edges.len();
    (0..n)
        .map(|k| {
            let (f, p) = (&edges[k], &edges[(k + n - 1) % n]);
            let s = d / (1.0 + p.n[0] * f.n[0] + p.n[1] * f.n[1]);
            [f.a[0] + (p.n[0] + f.n[0]) * s, f.a[1] + (p.n[1] + f.n[1]) * s]
        })
        .collect()
}

/// A study point (x, z) at height `y` in plan space.
pub fn plan(place: &Placement, p: [f64; 2], y: f64) -> Vec3 {
    place.point([p[0], y, p[1]])
}

/// A study point (x, z) in plan (x, y).
pub fn plan2(place: &Placement, p: [f64; 2]) -> Vec2 {
    let q = plan(place, p, 0.0);
    Vec2::new(q.x, q.y)
}

/// A study direction (x, z) in plan (x, y).
pub fn dir2(place: &Placement, d: [f64; 2]) -> Vec2 {
    let v = place.vector([d[0], 0.0, d[1]]);
    Vec2::new(v.x, v.y)
}

/// The part of the convex `poly` where `(q - p) . n <= 0`.
pub fn clip(poly: &[Vec2], p: Vec2, n: Vec2) -> Vec<Vec2> {
    let side = |q: Vec2| (q - p).dot(n);
    let mut out = Vec::with_capacity(poly.len() + 1);
    for i in 0..poly.len() {
        let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
        let (da, db) = (side(a), side(b));
        if da <= EPS {
            out.push(a);
        }
        if (da <= EPS) != (db <= EPS) {
            out.push(a.lerp(b, da / (da - db)));
        }
    }
    out
}

/// Twice the signed area of a polygon (positive counter-clockwise).
fn area2(poly: &[Vec2]) -> f64 {
    (0..poly.len()).map(|i| poly[i].cross(poly[(i + 1) % poly.len()])).sum()
}

/// The sense of a polygon's winding: 1 counter-clockwise, -1 clockwise.
pub fn area_sign(poly: &[Vec2]) -> f64 {
    if area2(poly) < 0.0 { -1.0 } else { 1.0 }
}

/// The area of a polygon.
pub fn area(poly: &[Vec2]) -> f64 {
    area2(poly).abs() / 2.0
}

/// The polygon counter-clockwise.
pub fn ccw(mut poly: Vec<Vec2>) -> Vec<Vec2> {
    if area2(&poly) < 0.0 {
        poly.reverse();
    }
    poly
}

/// The convex `poly` less the convex `hole`, as convex pieces: for each of the hole's edges, the part of `poly` outside
/// it and inside the edges before it.
pub fn subtract(poly: &[Vec2], hole: &[Vec2]) -> Vec<Vec<Vec2>> {
    let hole = ccw(hole.to_vec());
    let mut rest = poly.to_vec();
    let mut out = Vec::new();
    for i in 0..hole.len() {
        let (a, b) = (hole[i], hole[(i + 1) % hole.len()]);
        // The outward normal of a counter-clockwise edge.
        let n = Vec2::new(b.y - a.y, a.x - b.x);
        let outside = clip(&rest, a, -n);
        if area(&outside) > EPS {
            out.push(outside);
        }
        rest = clip(&rest, a, n);
        if area(&rest) <= EPS {
            return out;
        }
    }
    out
}

/// A finish key the ground level names, as a row's finish.
pub fn finish(key: &'static str, tag: PieceTag) -> Result<Finish> {
    Finish::parse(key).ok_or(LowerError::Unmapped {
        tag,
        why: "a finish key that isn't one",
    })
}

/// The convex `poly` without points within [`COINCIDENT`] of the one before or of the line through their neighbours (a
/// clip's near-repeats, which would cut into slivers).
pub fn clean(poly: &[Vec2]) -> Vec<Vec2> {
    let mut pts = poly.to_vec();
    let mut k = 0;
    while pts.len() >= 3 && k < pts.len() {
        let n = pts.len();
        let (a, p, b) = (pts[(k + n - 1) % n], pts[k], pts[(k + 1) % n]);
        let ab = b - a;
        let off = if ab.length() > 0.0 {
            ab.cross(p - a).abs() / ab.length()
        } else {
            0.0
        };
        if (p - a).length() <= COINCIDENT || off <= COINCIDENT {
            pts.remove(k);
            k = k.saturating_sub(1);
        } else {
            k += 1;
        }
    }
    pts
}

/// The rows of a slab: the convex plan outline `poly` from `z0` to `z1`, cut as the lowering cuts a prism; a cut piece
/// thinner than the part limit ([`MIN_THICKNESS`], a sliver where two cut lines nearly meet) is left out.
pub fn slab(poly: &[Vec2], z0: f64, z1: f64, key: &'static str, tag: PieceTag) -> Result<Vec<PartRow>> {
    let poly = clean(poly);
    if poly.len() < 3 || area(&poly) <= EPS {
        return Ok(Vec::new());
    }
    let plane = Plane::horizontal(Vec3::new(0.0, 0.0, z0));
    let fin = finish(key, tag)?;
    extrude(&plane, &cut(&poly), [0.0, z1 - z0])
        .iter()
        .filter(|s| s.size.iter().copied().fold(f64::INFINITY, f64::min) >= MIN_THICKNESS)
        .map(|s| PartRow::of(s, &fin, tag))
        .collect()
}

/// An upright box centred on `centre`, its length along the plan direction `along`, its sizes along it, across it and
/// up.
pub fn upright(centre: Vec3, along: Vec2, size: [f64; 3]) -> Solid {
    let u = Vec3::new(along.x, along.y, 0.0);
    cuboid(centre, u, Vec3::new(-along.y, along.x, 0.0), size)
}

/// A box from `a` to `b` (its axis, any slope), `across` wide along the plan normal of its run and `t` thick square to
/// both; `None` when `a` and `b` share their plan point.
pub fn sloped(a: Vec3, b: Vec3, across: f64, t: f64) -> Option<Solid> {
    let run = Vec2::new(b.x - a.x, b.y - a.y).normalise().ok()?;
    let u = (b - a).normalise().ok()?;
    let v = Vec3::new(-run.y, run.x, 0.0);
    let mid = Vec3::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0);
    Some(cuboid(mid, u, v, [(b - a).length(), across, t]))
}

/// The row of a solid with the finish `key`.
pub fn row(solid: &Solid, key: &'static str, tag: PieceTag) -> Result<PartRow> {
    PartRow::of(solid, &finish(key, tag)?, tag)
}
