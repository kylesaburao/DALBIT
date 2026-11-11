//! context_plan.py's plan helpers the generators call: `rect`, `box`, `turned_reach`, `rect_dist` and `catmull`,
//! computed in the Python's order of operations so their results have the Python's bits.

use serde::{Deserialize, Serialize};

use crate::pymath::{hypot, radians};
use crate::towers::Tower;

/// A plan rectangle (x0, y0, x1, y1), as context_plan.py's tuples.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct PlanRect {
    /// The west edge.
    pub x0: f64,
    /// The south edge.
    pub y0: f64,
    /// The east edge.
    pub x1: f64,
    /// The north edge.
    pub y1: f64,
}

impl PlanRect {
    /// The rectangle as context_plan.py's tuple order.
    pub fn as_array(&self) -> [f64; 4] {
        [self.x0, self.y0, self.x1, self.y1]
    }
}

/// The divisor that halves a slot's size (context_plan.py `w / 2`).
const HALF: f64 = 2.0;
/// The degrees from a square's side normal to its corner diagonal.
const CORNER_YAW: f64 = 45.0;
/// The degrees between a square's corners.
const QUARTER_TURN: f64 = 90.0;
/// A square's corners.
const CORNERS: u32 = 4;

/// A tower's slot rectangle (context_plan.py `rect(t)`).
pub fn rect(t: &Tower) -> PlanRect {
    let ((cx, cy), (w, d)) = (t.c, t.s);
    PlanRect {
        x0: cx - w / HALF,
        y0: cy - d / HALF,
        x1: cx + w / HALF,
        y1: cy + d / HALF,
    }
}

/// The rectangle of half sizes `rx`, `ry` round (`cx`, `cy`) (context_plan.py `box`).
pub fn box_rect(cx: f64, cy: f64, rx: f64, ry: f64) -> PlanRect {
    PlanRect {
        x0: cx - rx,
        y0: cy - ry,
        x1: cx + rx,
        y1: cy + ry,
    }
}

/// The plan half extents (x, y) of a square of half side `h` turned by `yaw` degrees, its corners pushed out by
/// `corner` along their diagonals (context_plan.py `turned_reach`).
pub fn turned_reach(h: f64, yaw: f64, corner: f64) -> (f64, f64) {
    let r = h * std::f64::consts::SQRT_2 + corner;
    let mut x = f64::NEG_INFINITY;
    let mut y = f64::NEG_INFINITY;
    for q in 0..CORNERS {
        let angle = radians(yaw + CORNER_YAW + QUARTER_TURN * f64::from(q));
        x = x.max(angle.cos().abs() * r);
        y = y.max(angle.sin().abs() * r);
    }
    (x, y)
}

/// The plan distance from (`px`, `py`) to rectangle `r`, zero inside it (context_plan.py `rect_dist`).
pub fn rect_dist(px: f64, py: f64, r: &PlanRect) -> f64 {
    let dx = (r.x0 - px).max(0.0).max(px - r.x1);
    let dy = (r.y0 - py).max(0.0).max(py - r.y1);
    hypot(dx, dy)
}

/// TaxiMotion's uniform Catmull-Rom point between `p1` and `p2` at `t` (context_plan.py `catmull`), per component
/// `0.5 * (2b + (c - a)t + (2a - 5b + 4c - d)t² + (3b - a - 3c + d)t³)` evaluated left to right, `t³` as `t ** 3`.
pub fn catmull<const N: usize>(p0: [f64; N], p1: [f64; N], p2: [f64; N], p3: [f64; N], t: f64) -> [f64; N] {
    const HALF_WEIGHT: f64 = 0.5;
    const TWO: f64 = 2.0;
    const THREE: f64 = 3.0;
    const FOUR: f64 = 4.0;
    const FIVE: f64 = 5.0;
    let mut out = [0.0; N];
    for (i, o) in out.iter_mut().enumerate() {
        let (a, b, c, d) = (p0[i], p1[i], p2[i], p3[i]);
        let quadratic = TWO * a - FIVE * b + FOUR * c - d;
        let cubic = THREE * b - a - THREE * c + d;
        *o = HALF_WEIGHT * (TWO * b + (c - a) * t + quadratic * t * t + cubic * t.powf(THREE));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn catmull_passes_through_its_middle_points() {
        let (a, b, c, d) = ([0.0, 0.0], [1.0, 2.0], [3.0, 5.0], [4.0, 4.0]);
        assert_eq!(catmull(a, b, c, d, 0.0), b);
        assert_eq!(catmull(a, b, c, d, 1.0), c);
    }

    #[test]
    fn rect_dist_is_zero_inside_and_straight_off_an_edge() {
        let r = box_rect(0.0, 0.0, 10.0, 5.0);
        assert_eq!(rect_dist(1.0, 1.0, &r), 0.0);
        assert_eq!(rect_dist(13.0, 0.0, &r), 3.0);
    }

    #[test]
    fn an_unturned_square_reaches_its_half_side() {
        let (x, y) = turned_reach(10.0, 0.0, 0.0);
        assert!((x - 10.0).abs() < 1e-9 && (y - 10.0).abs() < 1e-9);
    }
}
