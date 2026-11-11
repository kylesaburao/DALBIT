//! A kit tower's stone as the roof reads it (`seoul_roof_kit_faces.py`'s `stone_at`, `edge_stone_at` and `pushed`):
//! the face query's loop nearest the stage's root, and an outline pushed out with mitred corners. The Python holds
//! each height's answer in an LRU cache; these are pure functions, so a caller holds what it reuses.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::stone::TowerStoneSpec;

use crate::error::{Result, TowerKitError};
use crate::face::{Solids, face_section_of};
use crate::plan::{py_max, py_min};

/// `seoul_roof_kit_faces.py:48` `FOLD_EPS`: a corner whose edges' normals cancel to within this doubles back.
pub const FOLD_EPS: f64 = 1e-9;
/// `seoul_roof_geom.py:95` `EPS`: an edge whose squared length is under this reads as a point (`boundary_distance`).
pub const ROOF_GEOM_EPS: f64 = 1e-9;

/// `seoul_roof_geom.boundary_distance(poly, p)`: the least distance from `p` to the polygon's boundary.
#[must_use]
pub fn boundary_distance(poly: &[Vec2], p: Vec2) -> f64 {
    let mut best = f64::INFINITY;
    let n = poly.len();
    for k in 0..n {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        let (ex, ey) = (b.x - a.x, b.y - a.y);
        let ll = ex * ex + ey * ey;
        let u = if ll < ROOF_GEOM_EPS {
            0.0
        } else {
            py_max(0.0, py_min(1.0, ((p.x - a.x) * ex + (p.y - a.y) * ey) / ll))
        };
        let d = (p.x - (a.x + u * ex)).hypot(p.y - (a.y + u * ey));
        if d < best {
            best = d;
        }
    }
    best
}

/// The index of the loop nearest `root` (`min(loops, key=boundary_distance(o, root))`: the first on a tie), or `None`
/// for no loops.
#[must_use]
pub fn nearest_loop(loops: &[Vec<Vec2>], root: Vec2) -> Option<usize> {
    let mut best: Option<(usize, f64)> = None;
    for (i, o) in loops.iter().enumerate() {
        let d = boundary_distance(o, root);
        if best.is_none_or(|(_, bd)| d < bd) {
            best = Some((i, d));
        }
    }
    best.map(|(i, _)| i)
}

fn stone_of(spec: &TowerStoneSpec, root: Vec2, z: f64, which: Solids) -> Result<Vec<Vec2>> {
    let mut loops = face_section_of(spec, z, which)?.outlines;
    let i = nearest_loop(&loops, root).ok_or(TowerKitError::NoStone { key: spec.key.key(), z })?;
    Ok(loops.swap_remove(i))
}

/// `stone_at(spec, root)(z)`: the designed stone at `z` (every proud solid in it), its loop nearest `root` (the
/// stage's centre) where the section holds several.
pub fn stone_at(spec: &TowerStoneSpec, root: Vec2, z: f64) -> Result<Vec<Vec2>> {
    stone_of(spec, root, z, Solids::All)
}

/// `edge_stone_at(spec, root)(z)`: [`stone_at`] without the fins (no proud solid of kind `Fin`): the shaft, collar and
/// bands the roof's tower edge reads.
pub fn edge_stone_at(spec: &TowerStoneSpec, root: Vec2, z: f64) -> Result<Vec<Vec2>> {
    stone_of(spec, root, z, Solids::NoFins)
}

/// `seoul_roof_kit_faces._normal(a, b)`: the right-hand unit normal of `a -> b`.
fn normal(a: Vec2, b: Vec2) -> Vec2 {
    let d = dist(a, b);
    Vec2::new((b.y - a.y) / d, -(b.x - a.x) / d)
}

/// `pushed(outline, by)`: `outline` pushed out by `by`, each corner mitred; an error where it doubles back.
pub fn pushed(outline: &[Vec2], by: f64) -> Result<Vec<Vec2>> {
    let n = outline.len();
    let mut out = Vec::with_capacity(n);
    for i in 0..n {
        let (p, a, b) = (outline[(i + n - 1) % n], outline[i], outline[(i + 1) % n]);
        let (n0, n1) = (normal(p, a), normal(a, b));
        let bend = 1.0 + n0.x * n1.x + n0.y * n1.y;
        if bend < FOLD_EPS || bend.is_nan() {
            return Err(TowerKitError::Fold { at: a });
        }
        out.push(Vec2::new(
            a.x + (n0.x + n1.x) * by / bend,
            a.y + (n0.y + n1.y) * by / bend,
        ));
    }
    Ok(out)
}
