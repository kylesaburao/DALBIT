//! [`RectIndex`]: the checks' grid of turned rects (`seoul_landscape_geom.Index`, its cell [`INDEX_CELL`]), on
//! `spatial`'s grid: whether a point lies within a tolerance of any rect (`Index.covered`). A flat wedge's top
//! ([`crate::facts::Top::tri`]) is measured by its triangle, not the rect it halves.

use geom::{Aabb3, Vec2, Vec3};
use poly::Rect;
use poly::locate::dist_pt_poly;
use spatial::Grid3;

use crate::consts::checks::INDEX_CELL;
use crate::error::SiteError;

/// A grid of turned rects, each a `(cx, cy, hu, hv, yaw)` tuple.
#[derive(Clone, Debug)]
pub struct RectIndex {
    rects: Vec<Rect>,
    tris: Vec<Option<[Vec2; 3]>>,
    grid: Grid3<usize>,
}

/// A plan box as a flat `Aabb3` at z 0.
fn flat(lo: Vec2, hi: Vec2) -> Result<Aabb3, SiteError> {
    Aabb3::new(Vec3::new(lo.x, lo.y, 0.0), Vec3::new(hi.x, hi.y, 0.0)).map_err(|e| SiteError::Name(e.to_string()))
}

impl RectIndex {
    /// The index of `rects`.
    pub fn new(rects: &[[f64; 5]]) -> Result<Self, SiteError> {
        Self::with_tris(rects.iter().map(|r| (*r, None)))
    }

    /// The index of `items`, each a rect and, for a flat wedge's top, its triangle.
    pub fn with_tris(items: impl Iterator<Item = ([f64; 5], Option<[Vec2; 3]>)>) -> Result<Self, SiteError> {
        let mut grid = Grid3::new(INDEX_CELL)?;
        let mut out = Vec::new();
        let mut tris = Vec::new();
        for (i, (r, tri)) in items.enumerate() {
            let rect = Rect::new(Vec2::new(r[0], r[1]), r[2], r[3], r[4]);
            let c = rect.corners();
            let lo = c.iter().fold(c[0], |a, p| Vec2::new(a.x.min(p.x), a.y.min(p.y)));
            let hi = c.iter().fold(c[0], |a, p| Vec2::new(a.x.max(p.x), a.y.max(p.y)));
            grid.insert(i, flat(lo, hi)?)?;
            out.push(rect);
            tris.push(tri);
        }
        Ok(Self { rects: out, tris, grid })
    }

    /// Whether a rect lies within `tol` of `p` (`Index.covered`).
    pub fn covered(&self, p: Vec2, tol: f64) -> Result<bool, SiteError> {
        let reach = Vec2::new(tol, tol);
        let near = self.grid.query(&flat(p - reach, p + reach)?)?;
        Ok(near.into_iter().any(|i| match &self.tris[i] {
            Some(t) => dist_pt_poly(p, t) <= tol,
            None => self.rects[i].distance(p) <= tol,
        }))
    }

    /// How many rects.
    #[must_use]
    pub fn len(&self) -> usize {
        self.rects.len()
    }

    /// Whether there are none.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.rects.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_point_within_tol_of_a_turned_rect_is_covered() {
        let ix = RectIndex::new(&[[0.0, 0.0, 2.0, 1.0, 90.0], [100.0, 0.0, 1.0, 1.0, 0.0]]).unwrap();
        assert!(ix.covered(Vec2::new(0.5, 1.5), 0.0).unwrap());
        assert!(!ix.covered(Vec2::new(2.0, 0.0), 0.5).unwrap());
        assert!(ix.covered(Vec2::new(2.0, 0.0), 1.0).unwrap());
        assert!(ix.covered(Vec2::new(101.0, 1.0), 0.0).unwrap());
        assert!(!ix.covered(Vec2::new(50.0, 0.0), 1.0).unwrap());
    }
}
