//! 하늘문 SKY GATE's form law (`studio/context/seoul_tower_skygate.py`, brief 60 item 8): block 0 and block 1 chamfered
//! and concentric, their W sides across the bearing; above `SLAB_TOP` the slab split by an opening `OPENING_W` wide
//! into two legs (the arrival-side leg first) up to `LINTEL_FOOT`; the lintel, the slab's outline, to the archive's
//! 800 m.

use geom::Vec2;
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::facts::form::{Block, FaceKind, Shape};

use crate::form_query::Form;
use geom::pymath::radians;
use seoul_core::frames::Frames;
use serde::{Deserialize, Serialize};

use crate::error::Result;
use crate::kit_form::{chamfered, shape};

/// `BASE_W` (`seoul_tower_skygate.py`, item 8): block 0 across the bearing.
/// Python: `seoul_tower_skygate.py:156`.
pub const BASE_W: f64 = 565.0;
/// `BASE_D`: block 0 along it.
/// Python: `seoul_tower_skygate.py:156`.
pub const BASE_D: f64 = 395.0;
/// `BASE_TOP`: block 0's top, block 1's foot.
/// Python: `seoul_tower_skygate.py:157`.
pub const BASE_TOP: f64 = 1000.0;
/// `SLAB_W`: block 1, the legs' and the lintel's outline.
/// Python: `seoul_tower_skygate.py:158`.
pub const SLAB_W: f64 = 540.0;
/// `SLAB_D`.
/// Python: `seoul_tower_skygate.py:158`.
pub const SLAB_D: f64 = 375.0;
/// `SLAB_TOP`: block 1's top, the opening's foot.
/// Python: `seoul_tower_skygate.py:159`.
pub const SLAB_TOP: f64 = 1700.0;
/// `OPENING_W`: the opening across.
/// Python: `seoul_tower_skygate.py:160`.
pub const OPENING_W: f64 = 325.0;
/// `LINTEL_FOOT`: the opening's top, the lintel's foot.
/// Python: `seoul_tower_skygate.py:161`.
pub const LINTEL_FOOT: f64 = 2560.0;
/// `CHAMFER`: each cut's leg, a share of the block's shorter side.
/// Python: `seoul_tower_skygate.py:162`.
pub const CHAMFER: f64 = 0.15;
/// `TOP_M` (`seoul_towers_crown_gate.py`, answer 84): the archive's 800 m, SKY GATE's top.
/// Python: `seoul_towers_crown_gate.py:81`.
pub const TOP_M: f64 = 800.0;
/// `QUARTER_TURN`: chamfered's D axis (local y) is a quarter turn from its W axis.
/// Python: `seoul_tower_skygate.py:202`.
pub const QUARTER_TURN: f64 = 90.0;
/// `HALF`.
/// Python: `seoul_tower_skygate.py:203`.
pub const HALF: f64 = 0.5;
/// `STREET`.
/// Python: `seoul_tower_skygate.py:174`.
pub const STREET: f64 = 0.0;

/// SKY GATE's law: the arrival direction its arrival-side leg faces, its top and its collar's top.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct SkyGateLaw {
    /// `arrival(ctx)`: `seoul_towers_loft.axis_side(ctx, KEY, ALONG_AXIS)`, the unit arrival direction.
    pub toward: Vec2,
    /// `top(ctx) = ctx.z(TOP_M)`.
    pub top_z: f64,
    /// `_collar_heights(ctx)[1] = ctx.studs(SDIM.DRUM_TOP)`.
    pub collar_top: f64,
}

/// `_dot(a, b)`.
fn dot(a: Vec2, b: Vec2) -> f64 {
    a.x * b.x + a.y * b.y
}

/// `clip(shape, origin, normal)`: the part of a convex shape where `(p - origin) . normal <= 0`, its edge kinds kept,
/// the cut edge main.
#[must_use]
pub fn clip(sh: &Shape, origin: Vec2, normal: Vec2) -> Shape {
    let (pts, kinds) = (&sh.points, &sh.kinds);
    let n = pts.len();
    let side: Vec<f64> = pts
        .iter()
        .map(|p| dot(Vec2::new(p.x - origin.x, p.y - origin.y), normal))
        .collect();
    let mut out_pts = Vec::new();
    let mut out_kinds = Vec::new();
    for i in 0..n {
        let j = (i + 1) % n;
        let (p, q, sp, sq) = (pts[i], pts[j], side[i], side[j]);
        if sp <= 0.0 {
            out_pts.push(p);
            out_kinds.push(kinds[i]);
        }
        if (sp <= 0.0) != (sq <= 0.0) {
            let t = sp / (sp - sq);
            out_pts.push(Vec2::new(p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t));
            out_kinds.push(if sp <= 0.0 { FaceKind::Main } else { kinds[i] });
        }
    }
    let mut out = shape(out_pts);
    out.kinds = out_kinds;
    out
}

/// `_axes(bearing_deg)`: (turn, along): chamfered's turn for a D axis on the bearing, and the W axis.
fn axes(bearing_deg: f64) -> (f64, Vec2) {
    let turn = bearing_deg - QUARTER_TURN;
    (turn, Vec2::new(radians(turn).cos(), radians(turn).sin()))
}

/// `_legs(slab, centre, along, toward)`: (arrival-side leg, far leg), the slab beyond each of the opening's sides.
fn legs(slab: &Shape, c: Vec2, a: Vec2, toward: Vec2) -> (Shape, Shape) {
    let half = OPENING_W * HALF;
    let plus = clip(
        slab,
        Vec2::new(c.x + a.x * half, c.y + a.y * half),
        Vec2::new(-a.x, -a.y),
    );
    let minus = clip(slab, Vec2::new(c.x - a.x * half, c.y - a.y * half), a);
    if dot(a, toward) > 0.0 {
        (plus, minus)
    } else {
        (minus, plus)
    }
}

/// `_prism(sh, z0, z1)`.
fn prism(sh: Shape, z0: f64, z1: f64) -> Block {
    Block {
        bottom: sh.clone(),
        top: sh,
        z0,
        z1,
    }
}

impl SkyGateLaw {
    /// The law in a frame: the arrival direction (`dims.ARRIVAL` through the root), `ctx.z(TOP_M)` and the collar's
    /// top `ctx.studs(DRUM_TOP)`.
    #[must_use]
    pub fn new(ctx: &Frames, arrival_dir_deg: f64) -> Self {
        let r = radians(arrival_dir_deg);
        Self {
            toward: Vec2::new(r.cos(), r.sin()),
            top_z: ctx.z(TOP_M),
            collar_top: ctx.studs(DRUM_TOP),
        }
    }

    /// `form_at(centre, bearing_deg, toward, top_z)`: base, slab, the arrival-side leg, the far leg, the lintel.
    pub fn form_at(&self, centre: Vec2, bearing_deg: f64) -> Result<Form> {
        let (turn, along) = axes(bearing_deg);
        let base = chamfered(centre, BASE_W, BASE_D, CHAMFER, turn)?;
        let slab = chamfered(centre, SLAB_W, SLAB_D, CHAMFER, turn)?;
        let (leg_a, leg_f) = legs(&slab, centre, along, self.toward);
        let blocks = vec![
            prism(base, STREET, BASE_TOP),
            prism(slab.clone(), BASE_TOP, SLAB_TOP),
            prism(leg_a, SLAB_TOP, LINTEL_FOOT),
            prism(leg_f, SLAB_TOP, LINTEL_FOOT),
            prism(slab, LINTEL_FOOT, self.top_z),
        ];
        Ok(Form { blocks })
    }

    /// The collar's (z0, z1): `_collar_heights(ctx)`.
    #[must_use]
    pub fn collar(&self) -> (f64, f64) {
        (STREET, self.collar_top)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::pymath::isclose;

    #[test]
    fn the_legs_split_the_slab() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::ZERO.at_z(0.0),
            m_per_stud: 0.3,
            fall_z: 0.0,
        };
        // a bearing of 90 puts the W axis (along) on plan +x; toward +x makes the +x leg the arrival-side one
        let law = SkyGateLaw::new(&ctx, 0.0);
        let form = law.form_at(Vec2::ZERO, 90.0).unwrap();
        assert_eq!(form.blocks.len(), 5);
        let leg_a = &form.blocks[2].bottom;
        let leg_f = &form.blocks[3].bottom;
        let side = OPENING_W * HALF;
        assert!(leg_a.points.iter().all(|p| p.x >= side || isclose(p.x, side, 0.0)));
        assert!(leg_f.points.iter().all(|p| p.x <= -side || isclose(p.x, -side, 0.0)));
        assert_eq!(leg_a.points.len(), leg_a.kinds.len());
        assert_eq!(law.collar(), (0.0, 20.1 / 0.3));
        assert_eq!(form.top(), Some(800.0 / 0.3));
    }
}
