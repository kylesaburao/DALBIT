//! The drum's joint line (`studio/context/seoul_stadium_wall_dims.py` `pier_r`, `joint_line_apothem`, `joint_line`;
//! brief 60): the `PIER_COUNT`-gon with a facet centred on each pier bearing that a tower's collar is placed against.
//! Plan studs.

use geom::Vec2;
use geom::pymath::radians;
use seoul_core::consts::stadium::outer_apothem;
use seoul_core::consts::wall::{PIER_D, PIER_PHASE_DEG, PIER_PITCH_DEG, PIER_SHOE_MARGIN, half_facet, pier_count};
use seoul_core::frames::Frames;
use serde::{Deserialize, Serialize};

/// Halves a pier pitch.
const HALF: f64 = 2.0;

/// The joint line a meeting outline clears (`seoul_towerkit_form.meeting_line`'s line).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct JointLine {
    /// The polygon, CCW from the vertex half a pitch past the first pier bearing.
    pub points: Vec<Vec2>,
}

/// `pier_r(ctx)`: the outer pier's inner and outer faces along its bearing.
#[must_use]
pub fn pier_r(ctx: &Frames) -> (f64, f64) {
    let outer = ctx.studs(outer_apothem()) / half_facet().cos();
    (outer - PIER_D, outer)
}

/// `joint_line_apothem(ctx)`: a pier's outer face, its shoe's margin and `COPLANAR_SET` (Kit.Detail).
#[must_use]
pub fn joint_line_apothem(ctx: &Frames, coplanar_set: f64) -> f64 {
    pier_r(ctx).1 + PIER_SHOE_MARGIN + coplanar_set
}

/// `joint_line(ctx)`: the line, CCW from the vertex half a pitch past the first pier bearing.
#[must_use]
pub fn joint_line(ctx: &Frames, coplanar_set: f64) -> JointLine {
    let pitch = PIER_PITCH_DEG;
    let half = radians(pitch / HALF);
    let vertex_m = joint_line_apothem(ctx, coplanar_set) / ctx.studs(1.0) / half.cos();
    let points = (0..pier_count())
        .map(|k| {
            // k counts the piers, a few dozen: the cast is exact
            #[allow(clippy::cast_precision_loss)]
            let k = k as f64;
            let a = radians(PIER_PHASE_DEG + pitch / HALF + k * pitch);
            ctx.xy(vertex_m * a.cos(), vertex_m * a.sin())
        })
        .collect();
    JointLine { points }
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::pymath::{ISCLOSE_REL_TOL, hypot, isclose};

    #[test]
    fn a_facet_on_each_pier_bearing() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(0.0, 0.0).at_z(0.0),
            m_per_stud: 0.5,
            fall_z: 0.0,
        };
        let line = joint_line(&ctx, 0.02);
        assert_eq!(line.points.len(), pier_count());
        // the first facet's middle lies on archive 0 (plan -y) at the apothem
        let (a, b) = (line.points[line.points.len() - 1], line.points[0]);
        let mid = Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
        let apothem = joint_line_apothem(&ctx, 0.02);
        assert!(isclose(hypot(mid.x, mid.y), apothem, 0.0));
        assert!(mid.y < 0.0 && mid.x.abs() < apothem * ISCLOSE_REL_TOL);
    }
}
