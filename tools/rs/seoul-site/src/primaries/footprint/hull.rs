//! The footprint's hull (`seoul_towers_layout.hull`, `seoul_towers_layout.py:278`): the points rounded to
//! [`HULL_DIGITS`] places, then poly's monotone chain (the same chain, sort and side test as the Python's).

use geom::Vec2;
use seoul_core::pyround;

use crate::error::SiteError;
use crate::primaries::footprint::outline_error;

/// The places `hull` rounds each point to before the chain (`round(p[0], 6)`).
/// Python: `seoul_towers_layout.py:279`.
pub const HULL_DIGITS: i32 = 6;

/// `hull(points)`: the convex hull of the rounded points, counter-clockwise from the least (x, then y).
pub fn hull(points: &[Vec2]) -> Result<Vec<Vec2>, SiteError> {
    let rounded: Vec<Vec2> = points
        .iter()
        .map(|p| Vec2::new(pyround(p.x, HULL_DIGITS), pyround(p.y, HULL_DIGITS)))
        .collect();
    poly::convex::convex_hull(&rounded).map_err(outline_error)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rounds_then_drops_the_inner_and_side_points() {
        let got = hull(&[
            Vec2::new(0.0, 0.0),
            Vec2::new(2.000_000_000_1, 0.0),
            Vec2::new(1.0, 0.0),
            Vec2::new(2.0, 2.0),
            Vec2::new(0.0, 2.0),
            Vec2::new(1.0, 1.0),
        ])
        .unwrap();
        assert_eq!(
            got,
            vec![
                Vec2::new(0.0, 0.0),
                Vec2::new(2.0, 0.0),
                Vec2::new(2.0, 2.0),
                Vec2::new(0.0, 2.0)
            ]
        );
    }
}
