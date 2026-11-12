//! NEEDLE's fin pieces and roof-stone wraps (`studio/context/seoul_tower_needle_spec.py` `fin_start`, `_piece`,
//! `fin_pieces`, `fin_end`, `fins_at`, `wrap_reach`, `roof_wraps`, `ROOF_STONE_Z`) and its grown fin outline
//! (`seoul_tower_needle_plan.fin_outline` with `grow`), over `seoul_towerkit::needle`'s courses and fin law.
//! `collar_top` is NEEDLE's `COLLAR_TOP` (the placed form's collar top).

use geom::Vec2;
use seoul_towerkit::needle::{COURSES, FIN_THICK, FIN_TOPS, fin_normal, fin_reach, fin_tip, width_at};
use seoul_towerkit::plan::{HALVES, py_max, py_min};

use crate::error::{Result, TowersError};

/// `FIN_DRUM`: the drum-side fin's index in `FIN_TOPS`, the one fin standing from the collar's top.
/// Python: `seoul_tower_needle_spec.py:133`.
pub const FIN_DRUM: usize = 0;

/// One course's piece of a fin (`FinPiece`): course `i`, its heights, its projection past the course's face at each.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FinPiece {
    /// The course.
    pub i: usize,
    /// The foot.
    pub z0: f64,
    /// The top.
    pub z1: f64,
    /// The projection at the foot.
    pub proj0: f64,
    /// The projection at the top.
    pub proj1: f64,
}

/// `FIN_TOPS[k]`, or an error for no such fin.
fn fin_top(k: usize) -> Result<f64> {
    FIN_TOPS
        .get(k)
        .copied()
        .ok_or_else(|| TowersError::value(format!("seoul_tower_needle_spec: no fin {k}")))
}

/// `fin_start(k)`: `COLLAR_TOP` for the drum-side fin, the street for the others.
#[must_use]
pub fn fin_start(k: usize, collar_top: f64) -> f64 {
    if k == FIN_DRUM { collar_top } else { 0.0 }
}

/// `_piece(k, i)`: fin `k`'s piece on course `i`, or `None` where it doesn't reach past that course's face.
fn piece(k: usize, i: usize, collar_top: f64) -> Result<Option<FinPiece>> {
    let (c0, c1, _, _) = COURSES[i];
    // taper_at(_mid(i)) / 2: width_at of the course's own foot is the course's (course_at(c0) is i).
    let half = width_at(c0) / HALVES;
    let (z0, mut z1) = (py_max(fin_start(k, collar_top), c0), py_min(fin_top(k)?, c1));
    let (p0, mut p1) = (fin_tip(k, z0)? - half, fin_tip(k, z1)? - half);
    if z0 >= z1 || p0 <= 0.0 {
        return Ok(None);
    }
    if p1 < 0.0 {
        z1 = z0 + (z1 - z0) * p0 / (p0 - p1);
        p1 = 0.0;
    }
    Ok(Some(FinPiece {
        i,
        z0,
        z1,
        proj0: p0,
        proj1: p1,
    }))
}

/// `fin_pieces(k)`: fin `k` per course, from its first piece to the first course it doesn't reach past.
pub fn fin_pieces(k: usize, collar_top: f64) -> Result<Vec<FinPiece>> {
    let mut out = Vec::new();
    for i in 0..COURSES.len() {
        match piece(k, i, collar_top)? {
            Some(p) => out.push(p),
            None if out.is_empty() => {}
            None => break,
        }
    }
    Ok(out)
}

/// `fin_end(k)`: the top of fin `k`'s last piece.
pub fn fin_end(k: usize, collar_top: f64) -> Result<f64> {
    fin_pieces(k, collar_top)?
        .last()
        .map(|p| p.z1)
        .ok_or_else(|| TowersError::value(format!("seoul_tower_needle_spec: fin {k} has no pieces")))
}

/// `fins_at(z)`: the fins with a piece holding `z` (`z0 <= z < z1`).
pub fn fins_at(z: f64, collar_top: f64) -> Result<Vec<usize>> {
    let mut out = Vec::new();
    for k in 0..FIN_TOPS.len() {
        if fin_pieces(k, collar_top)?.iter().any(|p| p.z0 <= z && z < p.z1) {
            out.push(k);
        }
    }
    Ok(out)
}

/// `ROOF_STONE_Z`: the roof stones' undersides, the gaps between the courses.
#[must_use]
pub fn roof_stone_z() -> Vec<f64> {
    COURSES.windows(2).filter(|w| w[0].1 < w[1].0).map(|w| w[0].1).collect()
}

/// `wrap_reach(k, z)`: fin `k`'s outer line at the roof stone's underside `z`, past the face of the course standing
/// on the stone's top (`z + ROOF_STONE_T`).
pub fn wrap_reach(k: usize, z: f64, roof_stone_t: f64) -> Result<f64> {
    Ok(fin_tip(k, z)? - width_at(z + roof_stone_t) / HALVES)
}

/// The roof stone's values `roof_wraps` reads: `ROOF_STONE_T`, `ROOF_STONE_PROJ` and `ROOF_WRAP_PROJ`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RoofStone {
    /// `ROOF_STONE_T`.
    pub t: f64,
    /// `ROOF_STONE_PROJ`.
    pub proj: f64,
    /// `ROOF_WRAP_PROJ`.
    pub wrap_proj: f64,
}

/// `roof_wraps(z)`: the fins standing on the roof stone's top whose wrap passes the stone's ring.
pub fn roof_wraps(z: f64, stone: &RoofStone, collar_top: f64) -> Result<Vec<usize>> {
    let mut out = Vec::new();
    for k in fins_at(z + stone.t, collar_top)? {
        if wrap_reach(k, z, stone.t)? + stone.wrap_proj > stone.proj {
            out.push(k);
        }
    }
    Ok(out)
}

/// `fin_outline(centre, bearing, k, z, grow)`: fin `k`'s plan rectangle at `z`, `FIN_THICK` across, from the centre
/// out to its reach past its course's face, grown by `grow` on its three outer sides (the collar's and the roof
/// stones' wraps; `seoul_towerkit::needle::fin_outline` is the ungrown fin the law evaluates).
pub fn fin_outline(centre: Vec2, bearing: f64, k: usize, z: f64, grow: f64) -> Result<Vec<Vec2>> {
    let n = fin_normal(k, bearing);
    let t = Vec2::new(-n.y, n.x);
    let h = FIN_THICK / HALVES + grow;
    let reach = width_at(z) / HALVES + py_max(0.0, fin_reach(k, z)?) + grow;
    let tip = Vec2::new(centre.x + n.x * reach, centre.y + n.y * reach);
    let add = |p: Vec2, s: f64| Vec2::new(p.x + t.x * s, p.y + t.y * s);
    Ok(vec![add(centre, -h), add(tip, -h), add(tip, h), add(centre, h)])
}
