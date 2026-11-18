//! Annular sectors (render_plan.py's round footprints, `(cx, cy, r0, r1, a0, a1)`: r0 to r1 from (cx, cy), a0 to a1
//! degrees counter-clockwise from east, a1 - a0 of 360 or more a whole ring, r0 of 0 a disc): their distance, their
//! outline, their gap to a rect and the bar-lounge booth's two footprints.

use crate::consts::{LOUNGE_BOOTH_FRONT_R, LOUNGE_BOOTH_R, LOUNGE_BOOTH_TABLE_R, LOUNGE_BOOTH_WRAP};
use crate::num::{Float, Int, Num};
use crate::py;

/// An annular sector: cx, cy, r0, r1, a0, a1.
pub type Sector = [Num; 6];

/// render_plan.py:758 `sector_dist`: the exact plan distance from (px, py) to an annular sector (0 on or inside it).
/// Within its angles the nearest point is on the arc at the point's own angle; outside them (in the gap) it is on one
/// of the two end edges.
#[must_use]
pub fn sector_dist(px: Num, py_: Num, sec: &Sector) -> f64 {
    let [cx, cy, r0, r1, a0, a1] = *sec;
    let (dx, dy) = (px - cx, py_ - cy);
    let d = py::hypot(dx, dy);
    let ang = Float(py::degrees(py::atan2(dy, dx)));
    if a1 - a0 >= 360 || (ang - a0) % 360 <= a1 - a0 {
        return py::max_from(Float(0.0), [r0 - d, d - r1]).f();
    }
    let mut best = f64::INFINITY;
    for a in [a0, a1] {
        let (ux, uy) = (py::cos(py::radians(a)), py::sin(py::radians(a)));
        let t = py::min(py::max(dx * ux + dy * uy, r0), r1);
        best = best.min(py::hypot(dx - t * ux, dy - t * uy));
    }
    best
}

/// render_plan.py:774 `sector_outline`: points round an annular sector's outline (a disc or a whole ring: its outer
/// circle), `step` degrees apart.
#[must_use]
pub fn sector_outline(sec: &Sector, step: Num) -> Vec<[Num; 2]> {
    let [cx, cy, r0, r1, a0, a1] = *sec;
    let whole = a1 - a0 >= 360;
    let n = py::max(2, py::ceil((a1 - a0) / step));
    let arc: Vec<Num> = py::upto(n + 1).into_iter().map(|k| a0 + (a1 - a0) * k / n).collect();
    let at = |r: Num, a: Num| [cx + r * py::cos(py::radians(a)), cy + r * py::sin(py::radians(a))];
    let mut out: Vec<[Num; 2]> = arc.iter().map(|&a| at(r1, a)).collect();
    if !whole {
        out.extend(arc.iter().rev().map(|&a| at(r0, a)));
    }
    out
}

/// render_plan.py:786 `sector_rect_gap`: the plan distance between an annular sector and a rect (x0, y0, x1, y1):
/// its outline sampled every quarter degree against the rect, and the rect's corners against it.
#[must_use]
pub fn sector_rect_gap(sec: &Sector, r: &[Num; 4]) -> f64 {
    let [x0, y0, x1, y1] = *r;
    let pts = sector_outline(sec, Float(0.25));
    let mut g = f64::INFINITY;
    for [x, y] in pts {
        let h = py::hypot(
            py::max_from(Int(0), [x0 - x, x - x1]),
            py::max_from(Int(0), [y0 - y, y - y1]),
        );
        g = g.min(h);
    }
    for x in [x0, x1] {
        for y in [y0, y1] {
            g = g.min(sector_dist(x, y, sec));
        }
    }
    g
}

/// render_plan.py:795 `lounge_booth`: a bar-lounge booth's footprint: its banquette (seat front to the back's outer
/// face, LOUNGE_BOOTH_WRAP round from the far edge of its gap, the gap centred on `open_deg`) and its round table.
#[must_use]
pub fn lounge_booth(cx: Num, cy: Num, open_deg: Num) -> (Sector, Sector) {
    let a0 = open_deg + (360 - LOUNGE_BOOTH_WRAP) / 2;
    (
        [
            cx,
            cy,
            *LOUNGE_BOOTH_FRONT_R,
            *LOUNGE_BOOTH_R,
            a0,
            a0 + LOUNGE_BOOTH_WRAP,
        ],
        [cx, cy, Int(0), LOUNGE_BOOTH_TABLE_R, Int(0), Int(360)],
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A quarter ring: r 2 to 4, from east (0 degrees) to north (90).
    const QUARTER: Sector = [Int(0), Int(0), Int(2), Int(4), Int(0), Int(90)];
    /// A disc of radius 3.
    const DISC: Sector = [Int(0), Int(0), Int(0), Int(3), Int(0), Int(360)];

    #[test]
    fn a_point_inside_the_angles_measures_to_the_arcs() {
        assert!((sector_dist(Int(5), Int(0), &QUARTER) - 1.0).abs() < 1e-12);
        assert!(sector_dist(Int(3), Int(0), &QUARTER).abs() < 1e-12);
        assert!((sector_dist(Int(1), Int(0), &QUARTER) - 1.0).abs() < 1e-12);
    }

    #[test]
    fn a_point_in_the_gap_measures_to_an_end_edge() {
        // the nearer end edge's inner corner: (2, 0) from (0, -3)
        assert!((sector_dist(Int(0), Int(-3), &QUARTER) - 13f64.sqrt()).abs() < 1e-9);
        assert!((sector_dist(Int(-3), Int(0), &QUARTER) - 13f64.sqrt()).abs() < 1e-9);
    }

    #[test]
    fn an_outline_closes_a_disc_by_its_outer_circle_and_a_ring_by_both_arcs() {
        assert_eq!(sector_outline(&DISC, Int(2)).len(), 181);
        assert_eq!(sector_outline(&QUARTER, Int(2)).len(), 2 * 46);
    }

    #[test]
    fn a_rect_beside_a_disc_is_its_gap_away() {
        let gap = sector_rect_gap(&DISC, &[Int(5), Int(-1), Int(6), Int(1)]);
        assert!((gap - 2.0).abs() < 0.01);
    }

    #[test]
    fn a_booth_wraps_round_its_table() {
        let (bench, table) = lounge_booth(Int(10), Int(20), Int(270));
        assert_eq!(bench[5] - bench[4], LOUNGE_BOOTH_WRAP);
        assert_eq!(table[3], LOUNGE_BOOTH_TABLE_R);
    }
}
