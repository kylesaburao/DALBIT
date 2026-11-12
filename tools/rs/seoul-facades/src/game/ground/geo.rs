//! The ground level's plan geometry on the study's outlines (`study::poly`): points along an edge, an outline moved
//! out, a study point in plan; convex plan polygons (half-plane clip, subtraction, area); and the parts the ground
//! level is made of: a slab (an outline cut and extruded, the lowering's section cut) and an upright box along a plan
//! direction, each as a [`PartRow`] with its finish.

use geom::{Vec2, Vec3};
use seoul_core::finishes::FinishKey;

use crate::Result;
use crate::lower::limits::{COINCIDENT, MIN_THICKNESS};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::lower::section::{cut, cut_along};
use crate::lower::solid::{Plane, Solid, cuboid, extrude};
use crate::study::PieceTag;
use crate::study::poly::{Edge, EdgeTag, Offset, Poly, Pt, offset};

/// Points closer than this are one point, and a polygon with less area is none.
pub const EPS: f64 = 1e-6;

/// Whether `f` is a main side (tag `m`) rather than a chamfer.
pub fn is_main(f: &Edge) -> bool {
    f.tag == EdgeTag::Main
}

/// The outline `poly` moved `d` out (`offset(poly, d)`), its points.
pub fn offset_pts(poly: &Poly, d: f64) -> Vec<Pt> {
    offset(poly, Offset::Uniform(d)).pts
}

/// A study point (x, z) at height `y` in plan space.
pub fn plan(place: &Placement, p: Pt, y: f64) -> Vec3 {
    place.point([p[0], y, p[1]])
}

/// A study point (x, z) in plan (x, y).
pub fn plan2(place: &Placement, p: Pt) -> Vec2 {
    let q = plan(place, p, 0.0);
    Vec2::new(q.x, q.y)
}

/// A study direction (x, z) in plan (x, y).
pub fn dir2(place: &Placement, d: Pt) -> Vec2 {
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

/// Whether the convex `a` and the convex `b` share any area.
pub fn shares_area(a: &[Vec2], b: &[Vec2]) -> bool {
    let b = ccw(b.to_vec());
    let mut rest = a.to_vec();
    for i in 0..b.len() {
        let (p, q) = (b[i], b[(i + 1) % b.len()]);
        rest = clip(&rest, p, Vec2::new(q.y - p.y, p.x - q.x));
        if rest.len() < 3 {
            return false;
        }
    }
    area(&rest) > EPS
}

/// Whether the convex `a` and the convex `b` meet: share any area or touch along a side or at a corner.
pub fn meets(a: &[Vec2], b: &[Vec2]) -> bool {
    let b = ccw(b.to_vec());
    let mut rest = a.to_vec();
    for i in 0..b.len() {
        let (p, q) = (b[i], b[(i + 1) % b.len()]);
        rest = clip(&rest, p, Vec2::new(q.y - p.y, p.x - q.x));
        if rest.is_empty() {
            return false;
        }
    }
    true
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

/// The convex `poly` grown `d` out (each side moved `d` along its outward normal, the corners mitred), counter-clockwise.
pub fn grow(poly: &[Vec2], d: f64) -> Vec<Vec2> {
    let poly = ccw(poly.to_vec());
    let n = poly.len();
    let normal = |i: usize| {
        let e = poly[(i + 1) % n] - poly[i];
        let l = e.length();
        if l > 0.0 {
            Vec2::new(e.y / l, -e.x / l)
        } else {
            Vec2::ZERO
        }
    };
    (0..n)
        .map(|i| {
            let (a, b) = (normal((i + n - 1) % n), normal(i));
            let m = a + b;
            let den = 1.0 + a.dot(b);
            if den > EPS {
                poly[i] + m * (d / den)
            } else {
                poly[i] + b * d
            }
        })
        .collect()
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
pub fn slab(poly: &[Vec2], z0: f64, z1: f64, finish: &FinishKey, tag: PieceTag) -> Result<Vec<PartRow>> {
    let poly = clean(poly);
    if poly.len() < 3 || area(&poly) <= EPS {
        return Ok(Vec::new());
    }
    let plane = Plane::horizontal(Vec3::new(0.0, 0.0, z0));
    let rows = extrude(&plane, &cut(&poly), [0.0, z1 - z0])
        .iter()
        .filter(|s| s.size.iter().copied().fold(f64::INFINITY, f64::min) >= MIN_THICKNESS)
        .map(|s| PartRow::of(s, finish, tag))
        .collect::<crate::lower::Result<Vec<_>>>()?;
    Ok(rows)
}

/// [`slab`], keeping its sides along the plan direction `along` exact: cut as [`slab`] cuts when that lays no slope
/// flat, else along `along` ([`cut_along`]), so only the other sides are laid flat.
pub fn slab_along(
    poly: &[Vec2],
    z0: f64,
    z1: f64,
    finish: &FinishKey,
    tag: PieceTag,
    along: Vec2,
) -> Result<Vec<PartRow>> {
    let poly = clean(poly);
    if poly.len() < 3 || area(&poly) <= EPS {
        return Ok(Vec::new());
    }
    let plane = Plane::horizontal(Vec3::new(0.0, 0.0, z0));
    let whole = cut(&poly);
    let c = if whole.gap <= EPS {
        whole
    } else {
        cut_along(&poly, along)
    };
    let rows = extrude(&plane, &c, [0.0, z1 - z0])
        .iter()
        .filter(|s| s.size.iter().copied().fold(f64::INFINITY, f64::min) >= MIN_THICKNESS)
        .map(|s| PartRow::of(s, finish, tag))
        .collect::<crate::lower::Result<Vec<_>>>()?;
    Ok(rows)
}

/// An upright box centred on `centre`, its length along the plan direction `along`, its sizes along it, across it and
/// up.
pub fn upright(centre: Vec3, along: Vec2, size: [f64; 3]) -> Solid {
    let u = Vec3::new(along.x, along.y, 0.0);
    cuboid(centre, u, Vec3::new(-along.y, along.x, 0.0), size)
}

/// The row of a solid with `finish`.
pub fn row(solid: &Solid, finish: &FinishKey, tag: PieceTag) -> Result<PartRow> {
    Ok(PartRow::of(solid, finish, tag)?)
}
