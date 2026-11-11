//! Ear-clipping triangulation and the split of a simple polygon into convex parts (Hertel-Mehlhorn over the ear
//! clipping), both deterministic: the first ear in corner order is clipped, and the first mergeable pair in piece order
//! is merged, each time from the start again (as `seoul_landscape_geom.py` does).

use geom::Vec2;

use crate::eps::{COLLINEAR_EPS, CONVEX_EPS, EAR_EPS, MIN_POLYGON_SIDES, SIMPLE_AREA_EPS};
use crate::error::{PolyError, Result, finite_points};
use crate::locate::in_poly;
use crate::polygon::{ccw, drop_repeats, signed_area, turn_cross};
use crate::simple::{drop_collinear, first_crossing};

/// The polygon made ready for clipping: counter-clockwise, without repeated corners or corners on a straight run
/// ([`COLLINEAR_EPS`]), checked simple. An error when a corner isn't finite, fewer than three corners are left, its
/// area is at most [`SIMPLE_AREA_EPS`], or two sides meet away from their shared corner.
pub fn prepared(what: &'static str, poly: &[Vec2]) -> Result<Vec<Vec2>> {
    finite_points(what, poly)?;
    let p = drop_collinear(&ccw(&drop_repeats(poly)), COLLINEAR_EPS);
    if p.len() < MIN_POLYGON_SIDES {
        return Err(PolyError::TooFewPoints { what, count: p.len() });
    }
    if signed_area(&p) <= SIMPLE_AREA_EPS {
        return Err(PolyError::ZeroArea { what });
    }
    if first_crossing(&p).is_some() {
        return Err(PolyError::NotSimple { what });
    }
    Ok(p)
}

/// Whether corner `i` of `rest` is an ear: a left turn over [`EAR_EPS`] with no other corner (by value) inside or on
/// the triangle.
fn is_ear(rest: &[Vec2], i: usize) -> bool {
    let n = rest.len();
    let tri = [rest[(i + n - 1) % n], rest[i], rest[(i + 1) % n]];
    turn_cross(tri[0], tri[1], tri[2]) > EAR_EPS && !rest.iter().any(|q| !tri.contains(q) && in_poly(*q, &tri))
}

/// The simple polygon (either winding, convex or not) cut into counter-clockwise triangles that tile it, by ear
/// clipping (`triangulate` of `seoul_landscape_geom.py`): the polygon is [`prepared`] first, then the first ear in
/// corner order is clipped each round, its triangle running from the corner before the ear to the one after. Where no
/// ear is left but corners on a straight run are, those are dropped and the clipping goes on. An error for input
/// [`prepared`] refuses, or when no ear is found (never, for a simple polygon).
pub fn triangulate(poly: &[Vec2]) -> Result<Vec<[Vec2; 3]>> {
    const WHAT: &str = "triangulate";
    let mut rest = prepared(WHAT, poly)?;
    let mut out = Vec::with_capacity(rest.len().saturating_sub(2));
    while rest.len() > MIN_POLYGON_SIDES {
        let n = rest.len();
        if let Some(i) = (0..n).find(|&i| is_ear(&rest, i)) {
            out.push([rest[(i + n - 1) % n], rest[i], rest[(i + 1) % n]]);
            rest.remove(i);
            continue;
        }
        let straight = drop_collinear(&rest, COLLINEAR_EPS);
        if straight.len() == n {
            return Err(PolyError::NoEar { what: WHAT, left: n });
        }
        rest = straight;
    }
    if let [a, b, c] = rest[..] {
        out.push([a, b, c]);
    }
    Ok(out)
}

/// The union of two counter-clockwise polygons sharing a side (`u`, `v` in `a`, then `v`, `u` in `b`, by value), or
/// `None` when they share none (`merged` of `seoul_landscape_geom.py`): `a` from `v` round to `u`, then `b` between.
#[must_use]
pub fn merged(a: &[Vec2], b: &[Vec2]) -> Option<Vec<Vec2>> {
    let (na, nb) = (a.len(), b.len());
    for i in 0..na {
        let (u, v) = (a[i], a[(i + 1) % na]);
        for j in 0..nb {
            if b[j] == v && b[(j + 1) % nb] == u {
                let mut out: Vec<Vec2> = (0..na).map(|k| a[(i + 1 + k) % na]).collect();
                out.extend((1..nb.saturating_sub(1)).map(|k| b[(j + 1 + k) % nb]));
                return Some(out);
            }
        }
    }
    None
}

/// The simple polygon (either winding) as convex counter-clockwise pieces whose union it is (`convex_parts` of
/// `seoul_landscape_geom.py`): itself, [`prepared`], when convex; else its [`triangulate`] triangles merged across
/// shared sides while each union stays convex ([`CONVEX_EPS`]), the first such pair in piece order each round
/// (Hertel-Mehlhorn), each merged piece with its straight-run corners dropped. An error for input [`prepared`] refuses.
pub fn convex_parts(poly: &[Vec2]) -> Result<Vec<Vec<Vec2>>> {
    let p = prepared("convex_parts", poly)?;
    if crate::convex::is_convex(&p, CONVEX_EPS) {
        return Ok(vec![p]);
    }
    let mut parts: Vec<Vec<Vec2>> = triangulate(&p)?.into_iter().map(|t| t.to_vec()).collect();
    'merge: loop {
        for i in 0..parts.len() {
            for j in i + 1..parts.len() {
                if let Some(m) = merged(&parts[i], &parts[j])
                    && crate::convex::is_convex(&m, CONVEX_EPS)
                {
                    parts[i] = drop_collinear(&m, COLLINEAR_EPS);
                    parts.remove(j);
                    continue 'merge;
                }
            }
        }
        break;
    }
    Ok(parts)
}
