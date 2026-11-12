//! A kerb strip's geometry (`seoul_landscape.py:920`, `frames`; `:954`, `kerb_lengths`): the strip `D frame` wide a
//! joint off a box's side, and the strip in short lengths where an owner crosses it, so each length is cut clear on
//! its own and the kerb follows the owner's edge.

use geom::Vec2;

use crate::facts::PlanRect;

/// The strip (x0, y0, x1, y1) outside side `side` (0 west, 1 south, 2 east, 3 north) of `b`: `f` out, starting `g`
/// off the box; the west and east strips run the corners, the south and north ones between them and a joint past.
#[must_use]
pub fn strip(b: PlanRect, side: u8, f: f64, g: f64) -> PlanRect {
    let [x0, y0, x1, y1] = b;
    match side {
        0 => [x0 - f, y0 - f, x0 - g, y1 + f],
        2 => [x1 + g, y0 - f, x1 + f, y1 + f],
        1 => [x0 - g, y0 - f, x1 + g, y0 - g],
        _ => [x0 - g, y1 + g, x1 + g, y1 + f],
    }
}

/// A box (x0, y0, x1, y1) as a turned rect of yaw 0.
#[must_use]
pub fn rect_of(b: PlanRect) -> poly::Rect {
    let [a, bb, c, d] = b;
    poly::Rect::new(
        Vec2::new((a + c) / 2.0, (bb + d) / 2.0),
        (c - a) / 2.0,
        (d - bb) / 2.0,
        0.0,
    )
}

/// `b` as rects at most `step` long along its longer side (x on a tie), in order.
#[must_use]
pub fn kerb_lengths(b: PlanRect, step: f64) -> Vec<poly::Rect> {
    let [x0, y0, x1, y1] = b;
    let along_x = x1 - x0 >= y1 - y0;
    let (lo, hi) = if along_x { (x0, x1) } else { (y0, y1) };
    let n = ((hi - lo) / step).ceil().max(1.0);
    let d = (hi - lo) / n;
    (0..n as usize)
        .map(|i| {
            let (a, bb) = (lo + i as f64 * d, lo + (i as f64 + 1.0) * d);
            if along_x {
                poly::Rect::new(
                    Vec2::new((a + bb) / 2.0, (y0 + y1) / 2.0),
                    d / 2.0,
                    (y1 - y0) / 2.0,
                    0.0,
                )
            } else {
                poly::Rect::new(
                    Vec2::new((x0 + x1) / 2.0, (a + bb) / 2.0),
                    (x1 - x0) / 2.0,
                    d / 2.0,
                    0.0,
                )
            }
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_strip_in_lengths_covers_it_in_order() {
        let r = kerb_lengths([0.0, 0.0, 2.5, 6.0], 1.0);
        assert_eq!(r.len(), 6);
        assert!((r[0].centre.y - 0.5).abs() < 1e-12 && (r[5].centre.y - 5.5).abs() < 1e-12);
        assert!((r[0].hu - 1.25).abs() < 1e-12);
    }

    #[test]
    fn the_west_strip_runs_the_corners() {
        assert_eq!(strip([0.0, 0.0, 10.0, 4.0], 0, 6.0, 0.1), [-6.0, -6.0, -0.1, 10.0]);
        assert_eq!(strip([0.0, 0.0, 10.0, 4.0], 3, 6.0, 0.1), [-0.1, 4.1, 10.1, 10.0]);
    }
}
