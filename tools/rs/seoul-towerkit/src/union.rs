//! The face query's union (`seoul_towerkit_face.py`'s `_crossings`, `_split`, `_keep`, `_chain`, `_merge`, `_corners`
//! and `_union`): the boundary of a union of plan polygons, each owning its edge pieces (with their kinds and depths),
//! as closed loops of merged pieces. Not poly's: piece ownership, the shared-line rule (a shared line is kept once, by
//! the lowest owner, and only where both solids lie on the same side) and the collinear merge are the face query's own.

use geom::Vec2;
use geom::pymath::dist;

use crate::error::{Result, TowerKitError};
use crate::plan::{EPS, MIDDLE, along, before, edges, seg_dist, unit};

/// A face edge's kind (`seoul_towerkit_values.EDGE_KINDS`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum EdgeKind {
    /// `EDGE_STONE`: a pier stretch or a chamfer face.
    Stone,
    /// `EDGE_BAND`: a band's eave or a band-like proud solid.
    Band,
    /// `EDGE_FIN`: a fin or a pilaster.
    Fin,
    /// `EDGE_COLLAR`: a collar or its eave.
    Collar,
    /// `EDGE_RECESS`: a slot's recess, its depth behind the pier plane.
    Recess,
}

impl EdgeKind {
    /// The Python name (`"stone"`, `"band"`, `"fin"`, `"collar"`, `"recess"`).
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Stone => "stone",
            Self::Band => "band",
            Self::Fin => "fin",
            Self::Collar => "collar",
            Self::Recess => "recess",
        }
    }
}

/// An edge piece `a -> b` of one solid, with its kind and depth (`_Piece`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Piece {
    /// Its start.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// Its kind.
    pub kind: EdgeKind,
    /// Its depth (a recess's; 0 for every other kind).
    pub depth: f64,
}

/// `_winding(p, outline)`: the winding number of `outline` about `p`.
#[must_use]
pub fn winding(p: Vec2, outline: &[Vec2]) -> i32 {
    let mut w = 0;
    for (a, b) in edges(outline) {
        let side = (b - a).cross(p - a);
        if a.y <= p.y && p.y < b.y && side > 0.0 {
            w += 1;
        } else if b.y <= p.y && p.y < a.y && side < 0.0 {
            w -= 1;
        }
    }
    w
}

/// `_on_edge(p, outline)`: the index of the first edge `p` lies on within `EPS`.
fn on_edge(p: Vec2, outline: &[Vec2]) -> Option<usize> {
    edges(outline).position(|(a, b)| seg_dist(p, a, b) < EPS)
}

/// `_crossings(p, outline)`: the parameters along `p` where `outline`'s boundary meets or touches it.
fn crossings(p: &Piece, outline: &[Vec2], out: &mut Vec<f64>) {
    let d = p.b - p.a;
    let n2 = d.dot(d);
    for (c, e) in edges(outline) {
        for q in [c, e] {
            if seg_dist(q, p.a, p.b) < EPS {
                out.push((q - p.a).dot(d) / n2);
            }
        }
        let f = e - c;
        let den = d.cross(f);
        if den.abs() > EPS * (n2 * f.dot(f)).sqrt() {
            let t = (c - p.a).cross(f) / den;
            let u = (c - p.a).cross(d) / den;
            if (0.0..=1.0).contains(&u) {
                out.push(t);
            }
        }
    }
}

/// `_split(p, others)`: `p` cut wherever another outline's boundary meets it.
fn split(p: &Piece, others: &[&[Vec2]]) -> Vec<Piece> {
    let tol = EPS / dist(p.a, p.b);
    let mut all = Vec::new();
    for o in others {
        crossings(p, o, &mut all);
    }
    let mut ts: Vec<f64> = all.into_iter().filter(|&t| tol < t && t < 1.0 - tol).collect();
    ts.sort_by(f64::total_cmp);
    let mut cuts = vec![0.0];
    for t in ts {
        if cuts.last().is_some_and(|&last| t - last > tol) {
            cuts.push(t);
        }
    }
    cuts.push(1.0);
    cuts.windows(2)
        .map(|w| Piece {
            a: along(p.a, p.b, w[0]),
            b: along(p.a, p.b, w[1]),
            kind: p.kind,
            depth: p.depth,
        })
        .collect()
}

/// `_keep(p, owner, polys)`: whether piece `p` of polygon `owner` is on the union's boundary.
fn keep(p: &Piece, owner: usize, polys: &[Vec<Vec2>]) -> bool {
    let mid = along(p.a, p.b, MIDDLE);
    for (qi, poly) in polys.iter().enumerate() {
        if qi == owner {
            continue;
        }
        if let Some(k) = on_edge(mid, poly) {
            let (a, b) = (poly[k], poly[(k + 1) % poly.len()]);
            if (p.b - p.a).dot(b - a) < 0.0 || qi < owner {
                return false;
            }
        } else if winding(mid, poly) != 0 {
            return false;
        }
    }
    true
}

/// `_chain(pieces)`: the kept pieces joined end to start into closed loops.
fn chain(pieces: Vec<Piece>) -> Result<Vec<Vec<Piece>>> {
    let mut free = pieces;
    let mut loops = Vec::new();
    while !free.is_empty() {
        let mut lp = vec![free.remove(0)];
        loop {
            let (first, last) = (lp[0].a, lp[lp.len() - 1].b);
            if dist(last, first) < EPS {
                break;
            }
            let mut best: Option<(usize, f64)> = None;
            for (j, q) in free.iter().enumerate() {
                let d = dist(q.a, last);
                if best.is_none_or(|(_, bd)| d < bd) {
                    best = Some((j, d));
                }
            }
            match best {
                Some((j, d)) if d < EPS => lp.push(free.remove(j)),
                _ => return Err(TowerKitError::Unclosed { at: last }),
            }
        }
        loops.push(lp);
    }
    Ok(loops)
}

/// `_straight(d0, d1)`: whether direction `d1` continues `d0` without a turn.
fn straight(d0: Vec2, d1: Vec2) -> Result<bool> {
    if d0.dot(d1) <= 0.0 {
        return Ok(false);
    }
    Ok(unit(d0, "the union's straight test")?
        .cross(unit(d1, "the union's straight test")?)
        .abs()
        < EPS)
}

fn joins(p: &Piece, q: &Piece) -> Result<bool> {
    Ok(p.kind == q.kind && p.depth == q.depth && straight(p.b - p.a, q.b - q.a)?)
}

/// `_merge(loop)`: consecutive straight pieces of one kind and depth joined.
fn merge(lp: &[Piece]) -> Result<Vec<Piece>> {
    let mut start = 0;
    for i in 0..lp.len() {
        if !joins(&before(lp, i), &lp[i])? {
            start = i;
            break;
        }
    }
    let mut out: Vec<Piece> = Vec::new();
    for p in lp[start..].iter().chain(&lp[..start]) {
        match out.last_mut() {
            Some(last) if joins(last, p)? => {
                *last = Piece {
                    a: last.a,
                    b: p.b,
                    kind: p.kind,
                    depth: p.depth,
                };
            }
            _ => out.push(*p),
        }
    }
    Ok(out)
}

/// `_corners(loop)`: the loop's points where the line turns.
pub fn corners(lp: &[Piece]) -> Result<Vec<Vec2>> {
    let mut out = Vec::new();
    for i in 0..lp.len() {
        let prev = before(lp, i);
        if !straight(prev.b - prev.a, lp[i].b - lp[i].a)? {
            out.push(lp[i].a);
        }
    }
    Ok(out)
}

/// `_union(polys, owned)`: the boundary of the union of `polys` (each owning its pieces) as closed loops of merged
/// pieces.
pub fn union(polys: &[Vec<Vec2>], owned: &[Vec<Piece>]) -> Result<Vec<Vec<Piece>>> {
    let mut kept = Vec::new();
    for (owner, pieces) in owned.iter().enumerate() {
        let others: Vec<&[Vec2]> = polys
            .iter()
            .enumerate()
            .filter(|(qi, _)| *qi != owner)
            .map(|(_, p)| p.as_slice())
            .collect();
        for p in pieces {
            kept.extend(split(p, &others).into_iter().filter(|s| keep(s, owner, polys)));
        }
    }
    chain(kept)?.iter().map(|lp| merge(lp)).collect()
}
