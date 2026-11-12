//! The grounds the path lamps and groves read (`seoul_landscape.py:1064`, `:1090`): the frame's bounds and the
//! ground's run east (`Site.inside`, `Site.areas`), the fills' tops from the `paved` and `lawn` keep-outs (`Index` over
//! `Out.surfaces`), and the owners' outlines with the site's blocks. A candidate is tested against these, never against
//! placed rows.

use geom::Vec2;
use poly::Rect;

use crate::facts::PlanRect;
use crate::pieces::put::clear_of;

/// The grounds a piece is tested against.
#[derive(Clone, Debug)]
pub struct Ground<'a> {
    /// The root.
    pub root: Vec2,
    /// The frame's bounds.
    pub bounds: PlanRect,
    /// The ground's run east of the plate's edge, when there is one.
    pub east: Option<PlanRect>,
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
    /// Whether `p` lies on the grounds (the bounds, or the run east from the bounds' west edge), at least `margin` in
    /// from their outer edges (`Site.inside`).
    #[must_use]
    pub fn inside(&self, p: Vec2, margin: f64) -> bool {
        let b = self.bounds;
        let east = self.east.map(|e| [b[0], e[1], e[2], e[3]]);
        std::iter::once(b)
            .chain(east)
            .any(|r| r[0] + margin <= p.x && p.x <= r[2] - margin && r[1] + margin <= p.y && p.y <= r[3] - margin)
    }

    /// The grounds' east edge at its furthest (`max(r[2] for r in Site.areas())`).
    #[must_use]
    pub fn x1(&self) -> f64 {
        self.east.map_or(self.bounds[2], |e| self.bounds[2].max(e[2]))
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
    fn the_run_east_starts_at_the_bounds_west_edge() {
        let g = Ground {
            root: Vec2::ZERO,
            bounds: [0.0, 0.0, 10.0, 10.0],
            east: Some([10.0, 2.0, 20.0, 8.0]),
            paved: &[],
            lawn: &[],
            owners: vec![],
        };
        assert!(g.inside(Vec2::new(15.0, 5.0), 1.0));
        assert!(!g.inside(Vec2::new(15.0, 9.0), 0.0));
        assert!(g.inside(Vec2::new(5.0, 7.5), 0.5));
        assert_eq!(g.x1(), 20.0);
    }

    #[test]
    fn a_point_within_tol_of_a_turned_rect_is_covered() {
        let r = [Rect::new(Vec2::ZERO, 2.0, 1.0, 90.0)];
        assert!(covered(&r, Vec2::new(0.5, 1.5), 0.0));
        assert!(!covered(&r, Vec2::new(2.0, 0.0), 0.5));
        assert!(covered(&r, Vec2::new(2.0, 0.0), 1.0));
    }
}
