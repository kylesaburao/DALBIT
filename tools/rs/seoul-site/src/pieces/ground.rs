//! The grounds the path lamps and groves test a candidate against (`seoul_landscape.py:1064`, `:1090`): the Site's
//! view (its bounds and the ground's run east, `SiteView::inside`), the fills' tops from the `paved` and `lawn`
//! keep-outs (`Index` over `Out.surfaces`), and the owners' outlines with the site's blocks. Never placed rows.

use geom::Vec2;
use poly::Rect;

use crate::pieces::put::clear_of;
use crate::primaries::view::SiteView;

/// The grounds a piece is tested against.
#[derive(Clone, Debug)]
pub struct Ground<'a> {
    /// The Site's view.
    pub view: &'a SiteView,
    /// The walkable tops (the `paved` keep-outs).
    pub paved: &'a [Rect],
    /// The lawn's tops (the `lawn` keep-outs).
    pub lawn: &'a [Rect],
    /// The owners' outlines and the site's blocks (and, for the groves, the yard).
    pub owners: Vec<&'a [Vec2]>,
}

/// Whether a rect of `rects` lies within `tol` of `p` (`Index.covered`).
#[must_use]
pub fn covered(rects: &[Rect], p: Vec2, tol: f64) -> bool {
    rects.iter().any(|r| r.distance(p) <= tol)
}

impl Ground<'_> {
    /// The grounds' east edge at its furthest (`max(r[2] for r in Site.areas())`).
    #[must_use]
    pub fn x1(&self) -> f64 {
        self.view.areas().iter().map(|r| r[2]).fold(f64::NEG_INFINITY, f64::max)
    }

    /// Whether `p` stands at least `reach` off every owner (`dist_pt_poly`).
    #[must_use]
    pub fn clear_of_owners(&self, p: Vec2, reach: f64) -> bool {
        clear_of(p, &self.owners, reach)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_point_within_tol_of_a_turned_rect_is_covered() {
        let r = [Rect::new(Vec2::ZERO, 2.0, 1.0, 90.0)];
        assert!(covered(&r, Vec2::new(0.5, 1.5), 0.0));
        assert!(!covered(&r, Vec2::new(2.0, 0.0), 0.5));
        assert!(covered(&r, Vec2::new(2.0, 0.0), 1.0));
    }
}
