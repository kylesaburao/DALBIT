//! The towers' ring 0s and the nearest tower (`seoul_towers_venue_checks.tower_of`, `seoul_towers_kit.rings`): the
//! layout's convex-polygon helpers (`seoul_towers_layout.area`, `ccw`, `inside`, `poly_dist`) and a kit form's lowest
//! ring ([`ring0`]).

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towerkit::fins::hull;
use seoul_towerkit::form::outline_at;

use crate::error::{Result, TowersError};

/// Within a convex polygon's edges by this, as a cross product (`EPS`, `studio/context/seoul_towers_layout.py:170`):
/// `inside`'s slack and `poly_dist`'s least squared edge length.
pub const LAYOUT_EPS: f64 = 1e-6;

/// The polygon's signed area (`seoul_towers_layout.area`).
fn area(poly: &[Vec2]) -> f64 {
    let n = poly.len();
    (0..n)
        .map(|k| poly[k].x * poly[(k + 1) % n].y - poly[(k + 1) % n].x * poly[k].y)
        .sum::<f64>()
        / 2.0
}

/// The polygon counter-clockwise (`seoul_towers_layout.ccw`).
#[must_use]
pub fn ccw(poly: &[Vec2]) -> Vec<Vec2> {
    let mut out = poly.to_vec();
    if area(poly) <= 0.0 {
        out.reverse();
    }
    out
}

/// `p` within a convex counter-clockwise polygon, edges included (`seoul_towers_layout.inside`).
fn inside(poly: &[Vec2], p: Vec2) -> bool {
    let n = poly.len();
    (0..n).all(|k| {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) >= -LAYOUT_EPS
    })
}

/// The distance from `p` to a convex counter-clockwise polygon, 0 inside (`seoul_towers_layout.poly_dist`).
#[must_use]
pub fn poly_dist(poly: &[Vec2], p: Vec2) -> f64 {
    if inside(poly, p) {
        return 0.0;
    }
    let mut best = f64::INFINITY;
    let Some(&last) = poly.last() else {
        return best;
    };
    let mut a = last;
    for &b in poly {
        let ab = b - a;
        let t = ((p - a).dot(ab) / (ab.x * ab.x + ab.y * ab.y).max(LAYOUT_EPS)).clamp(0.0, 1.0);
        let d = geom::pymath::hypot(p.x - (a.x + ab.x * t), p.y - (a.y + ab.y * t));
        if d < best {
            best = d;
        }
        a = b;
    }
    best
}

/// `tower_of(centre, towers)`: of the towers' ring 0s (in `TOWERS`' order), the first nearest `centre`.
pub fn tower_of(centre: Vec2, rings: &[(TowerKey, Vec<Vec2>)]) -> Result<TowerKey> {
    let mut best: Option<(f64, TowerKey)> = None;
    for (key, ring) in rings {
        let gap = poly_dist(&ccw(ring), centre);
        if best.is_none_or(|(b, _)| gap < b) {
            best = Some((gap, *key));
        }
    }
    best.map(|(_, k)| k)
        .ok_or_else(|| TowersError::value("seoul_towers.housed: no tower's ring 0 to measure to"))
}

/// The form's runs of heights (`seoul_towers_kit._runs`): each pair of successive block ends with the blocks standing
/// over its middle.
fn runs(form: &PlacedForm) -> Vec<(f64, f64, Vec<usize>)> {
    let mut zs: Vec<f64> = form.blocks.iter().flat_map(|b| [b.z0, b.z1]).collect();
    zs.sort_by(f64::total_cmp);
    zs.dedup();
    zs.windows(2)
        .map(|w| {
            let mid = (w[0] + w[1]) / 2.0;
            let blocks = (0..form.blocks.len())
                .filter(|&i| form.blocks[i].z0 <= mid && mid < form.blocks[i].z1)
                .collect();
            (w[0], w[1], blocks)
        })
        .collect()
}

/// A run's bottom ring (`_pair`'s first): one block's outline, else the hull of the blocks' outlines.
fn bottom(form: &PlacedForm, za: f64, blocks: &[usize]) -> Vec<Vec2> {
    if let [one] = blocks {
        return outline_at(&form.blocks[*one], za);
    }
    let points: Vec<Vec2> = blocks.iter().flat_map(|&i| outline_at(&form.blocks[i], za)).collect();
    hull(&points)
}

/// The form's ring 0 (module doc): the lowest run's bottom ring with its longest edge halved until it has as many
/// points as the most any run's bottom ring has (`_split`, the first longest edge on a tie). An error for a form with
/// no run over which a block stands.
pub fn ring0(form: &PlacedForm) -> Result<Vec<Vec2>> {
    let rings: Vec<Vec<Vec2>> = runs(form)
        .into_iter()
        .filter(|(_, _, blocks)| !blocks.is_empty())
        .map(|(za, _, blocks)| bottom(form, za, &blocks))
        .collect();
    let n = rings.iter().map(Vec::len).max().unwrap_or(0);
    let Some(mut lo) = rings.into_iter().next() else {
        return Err(TowersError::value("seoul_towers_kit.rings: the form has no blocks"));
    };
    while lo.len() < n {
        let m = lo.len();
        let mut k = 0;
        for i in 1..m {
            if dist(lo[i], lo[(i + 1) % m]) > dist(lo[k], lo[(k + 1) % m]) {
                k = i;
            }
        }
        let (a, b) = (lo[k], lo[(k + 1) % m]);
        lo.insert(k + 1, Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0));
    }
    Ok(lo)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_distance_is_zero_inside_and_to_the_edge_outside() {
        let sq = [
            Vec2::new(0.0, 0.0),
            Vec2::new(2.0, 0.0),
            Vec2::new(2.0, 2.0),
            Vec2::new(0.0, 2.0),
        ];
        assert_eq!(poly_dist(&sq, Vec2::new(1.0, 1.0)), 0.0);
        assert_eq!(poly_dist(&sq, Vec2::new(5.0, 1.0)), 3.0);
        let cw: Vec<Vec2> = sq.iter().rev().copied().collect();
        assert_eq!(ccw(&cw), sq);
    }
}
