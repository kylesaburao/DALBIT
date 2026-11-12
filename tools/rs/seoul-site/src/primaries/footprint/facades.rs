//! The Stage B footprint (package S7): a tower's footprint from b6's Towers facts ([`crate::inputs::towers_facts`])
//! with Stage A's cut outside the drum's outer line ([`super::cut`]).
//!
//! - **The polygon** (`points`: bounds and setbacks) is the facts' `footprint`, the hull of everything at grade, cut.
//! - **The parts** (`parts`: the owner every fill keeps clear of) are the facts' `gradeParts`, then the hall's outline
//!   (the hall is the tower's at grade), each cut: a part wholly inside the line is under the drum and dropped, a part
//!   the line crosses is split into the convex parts of what is left (`poly::triangulate::convex_parts`), and a part
//!   clear of it is kept as b6 wrote it. Their union is the tower's grade outline outside the line.
//! - **The hull's parts** (`hull_parts`) are the cut polygon's convex parts: the plaza, exits and lawn stop there, and
//!   `site.apron.<T>` lays the polygon less the parts.

use geom::Vec2;
use poly::polygon::ccw;
use seoul_core::consts::drum::outer_line;
use seoul_core::frames::Frames;

use super::cut::{cut_outside, inside};
use super::outline_error;
use crate::error::SiteError;
use crate::facts::Footprint;
use crate::inputs::towers_facts::TowerFacts;

/// What the cut does to one convex piece.
enum Cut {
    /// Wholly inside the line: dropped.
    Under,
    /// Clear of the line: kept as it is.
    Clear,
    /// Crossed by the line: what is left outside it.
    Left(Vec<Vec2>),
}

/// The convex piece `q` against the drum's outer line `line` (the module doc's rule).
fn cut_piece(ctx: &Frames, q: &[Vec2], line: &[Vec2]) -> Result<Cut, SiteError> {
    if q.iter().all(|&p| inside(line, p)) {
        return Ok(Cut::Under);
    }
    let left = cut_outside(ctx, q, line)?;
    if left.len() == q.len() && q.iter().all(|p| left.contains(p)) {
        return Ok(Cut::Clear);
    }
    Ok(Cut::Left(left))
}

/// The Stage B footprint of the tower `facts` names (module doc).
pub fn footprint_of(facts: &TowerFacts, ctx: &Frames) -> Result<Footprint, SiteError> {
    let line = outer_line(ctx);
    let bound = ccw(&facts.footprint);
    let points = ccw(&cut_outside(ctx, &bound, &line)?);
    let mut parts = Vec::with_capacity(facts.grade_parts.len() + 1);
    for q in facts.grade_parts.iter().chain(std::iter::once(&facts.hall.outline)) {
        let q = ccw(q);
        match cut_piece(ctx, &q, &line)? {
            Cut::Under => {}
            Cut::Clear => parts.push(q),
            Cut::Left(left) => parts.extend(poly::triangulate::convex_parts(&left).map_err(outline_error)?),
        }
    }
    let hull_parts = poly::triangulate::convex_parts(&points).map_err(outline_error)?;
    Ok(Footprint {
        tower: facts.tower,
        points,
        parts,
        hull_parts,
        bound,
        drum_line: line,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn frames() -> Frames {
        Frames {
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 1.0,
            fall_z: 0.0,
        }
    }

    fn square(c: Vec2, h: f64) -> Vec<Vec2> {
        vec![
            Vec2::new(c.x - h, c.y - h),
            Vec2::new(c.x + h, c.y - h),
            Vec2::new(c.x + h, c.y + h),
            Vec2::new(c.x - h, c.y + h),
        ]
    }

    #[test]
    fn a_piece_is_dropped_kept_or_left_by_where_it_stands() {
        let ctx = frames();
        let line = square(Vec2::ZERO, 10.0);
        assert!(matches!(
            cut_piece(&ctx, &square(Vec2::ZERO, 1.0), &line).unwrap(),
            Cut::Under
        ));
        assert!(matches!(
            cut_piece(&ctx, &square(Vec2::new(30.0, 0.0), 1.0), &line).unwrap(),
            Cut::Clear
        ));
        let Cut::Left(left) = cut_piece(&ctx, &square(Vec2::new(10.0, 10.0), 5.0), &line).unwrap() else {
            panic!("the corner square crosses the line");
        };
        // the square's area less the quarter inside the line
        assert_eq!(poly::polygon::area(&left), 100.0 - 25.0);
    }
}
