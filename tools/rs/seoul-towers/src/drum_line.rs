//! The stadium drum's plan lines as the towers meet them, and the plane helpers placement and the joint use
//! (`studio/context/seoul_towers_drum_line.py`, s4; answers 88, 89 and 91): the subset these nodes read, each under
//! its Python name with the Python's operation order. Plan studs; angles plan degrees about the root.

use std::cmp::Ordering;

use geom::Vec2;
use seoul_core::consts::drum::r_out;
use seoul_core::frames::Frames;

/// The drum ring, the outer line, the plane helpers and their tolerances live in `seoul_core::consts::drum`, which
/// the Stadium's forks read too.
pub use seoul_core::consts::drum::{
    COLLINEAR, PARALLEL, angle_of, archive_dir, clearance, drum_ring, outer_line, ray_hits,
};
pub(crate) use seoul_core::consts::drum::{py_max, py_min};

use crate::error::Result;

/// `FULL_TURN`.
/// Python: `seoul_towers_drum_line.py:43`.
pub const FULL_TURN: f64 = 360.0;
/// `HALF_TURN`.
/// Python: `seoul_towers_drum_line.py:43`.
pub const HALF_TURN: f64 = 180.0;

/// `seam_line(ctx)`: [`drum_ring`] at the glazing's outer face (`R_OUT`), the joint's seam.
#[must_use]
pub fn seam_line(ctx: &Frames) -> Vec<Vec2> {
    drum_ring(ctx, r_out())
}

/// `offset(poly, d)`: `seoul_core::consts::drum::offset` with the crate's error.
pub fn offset(poly: &[Vec2], d: f64) -> Result<Vec<Vec2>> {
    Ok(seoul_core::consts::drum::offset(poly, d)?)
}

/// `wrap(deg)`: an angle in (-180, 180] (`math.fmod`, then one turn either way).
#[must_use]
pub fn wrap(deg: f64) -> f64 {
    let a = deg % FULL_TURN;
    if a <= -HALF_TURN {
        a + FULL_TURN
    } else if a > HALF_TURN {
        a - FULL_TURN
    } else {
        a
    }
}

/// Python's ordering of two floats in a sort: less, greater, else equal.
pub(crate) fn py_cmp(a: f64, b: f64) -> Ordering {
    if a < b {
        Ordering::Less
    } else if a > b {
        Ordering::Greater
    } else {
        Ordering::Equal
    }
}

/// Python's ordering of `(f, (x, y))` tuples.
pub(crate) fn py_cmp_keyed(a: (f64, Vec2), b: (f64, Vec2)) -> Ordering {
    py_cmp(a.0, b.0)
        .then_with(|| py_cmp(a.1.x, b.1.x))
        .then_with(|| py_cmp(a.1.y, b.1.y))
}

/// `between(ctx, poly, p, q)`: `poly`'s vertices whose angle about the root lies strictly between `p`'s and `q`'s
/// (the shorter way), from `p` to `q`.
#[must_use]
pub fn between(ctx: &Frames, poly: &[Vec2], p: Vec2, q: Vec2) -> Vec<Vec2> {
    let (a, b) = (angle_of(ctx, p), angle_of(ctx, q));
    let span = wrap(b - a);
    let mut picked: Vec<(f64, Vec2)> = poly.iter().map(|&v| (wrap(angle_of(ctx, v) - a) / span, v)).collect();
    picked.sort_by(|x, y| py_cmp_keyed(*x, *y));
    picked
        .into_iter()
        .filter(|(f, _)| 0.0 < *f && *f < 1.0)
        .map(|(_, v)| v)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wrap_keeps_minus_half_out() {
        assert_eq!(wrap(-180.0), 180.0);
        assert_eq!(wrap(540.0), 180.0);
        assert_eq!(wrap(-190.0), 170.0);
        assert_eq!(wrap(190.0), -170.0);
    }

    #[test]
    fn between_runs_the_short_way() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 1.0,
            fall_z: 0.0,
        };
        let ring = drum_ring(&ctx, 10.0);
        let p = Vec2::new(10.0, -0.5);
        let q = Vec2::new(10.0, 1.0);
        let got = between(&ctx, &ring, p, q);
        // p and q at plan -2.9 and 5.7 degrees: of the ring's vertices (plan angle = archive angle - 90, a vertex
        // every 3 degrees) those at plan 0 and 3 lie between
        assert_eq!(got.len(), 2);
        assert!(angle_of(&ctx, got[0]) < angle_of(&ctx, got[1]));
    }
}
