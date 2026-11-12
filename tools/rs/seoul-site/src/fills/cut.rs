//! The cut every course over the plaza takes against the towers (`tower_cut`, `seoul_landscape.py:132`): a rect clear
//! of the footprints' convex parts by a joint, fitted by [`poly::fit::clip_fit`]'s deterministic bisection (ruling R1)
//! so each cut end lies within a kerb's width (`D["frame"]`, [`D_FRAME`]) of the footprint, where the kerb along the
//! tower's face (or its walk) covers it. Read by the plaza (S4) and the exits (S5).

use geom::Vec2;
use poly::Rect;
use poly::fit::clip_fit;

use crate::consts::base::D_FRAME;
use crate::consts::geom::MIN_PIECE;

/// `rect` (none: nothing) clear of `parts` (the footprints' convex parts, `Site.solid_parts`) by `joint`, in pieces
/// whose cut ends lie within [`D_FRAME`] of the footprint (`tower_cut`).
#[must_use]
pub fn tower_cut(rect: Option<&Rect>, parts: &[&[Vec2]], joint: f64) -> Vec<Rect> {
    rect.map_or_else(Vec::new, |r| clip_fit(r, parts, joint, D_FRAME, MIN_PIECE))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_rect_clear_of_the_parts_stands_and_none_gives_nothing() {
        let part = [
            Vec2::new(10.0, 0.0),
            Vec2::new(20.0, 0.0),
            Vec2::new(20.0, 10.0),
            Vec2::new(10.0, 10.0),
        ];
        let parts: [&[Vec2]; 1] = [&part];
        let r = Rect::new(Vec2::new(0.0, 5.0), 2.0, 2.0, 0.0);
        assert_eq!(tower_cut(Some(&r), &parts, 0.1), vec![r]);
        assert!(tower_cut(None, &parts, 0.1).is_empty());
        let over = Rect::new(Vec2::new(9.0, 5.0), 4.0, 2.0, 0.0);
        let cut = tower_cut(Some(&over), &parts, 0.1);
        assert_eq!(cut.len(), 1);
        assert!((cut[0].centre.x + cut[0].hu - 9.9).abs() < 1e-9);
    }
}
