//! A tower's placement (the plan's section 7): the study's (x, y, z) is the Roblox local (X, Y, Z) about the tower's
//! axis, turned about Y by the yaw (`CFrame.Angles(0, rad(yaw), 0)`), then moved to the plan centre; plan x is world
//! X, plan y is -world Z, plan z is up (the study's y, street at 0). The study's +x lands at plan angle `yaw` and its
//! +z at `yaw - 90`.

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;

/// Where one tower stands and how it turns. The caller passes each tower's turn (GUST 29.072, NEEDLE 270, SKY GATE
/// -209.037 degrees); the lowering holds no table of them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Placement {
    /// The tower.
    pub tower: TowerKey,
    /// The tower's axis in plan (x, y).
    pub centre: [f64; 2],
    /// The turn about Roblox Y, degrees.
    pub yaw_deg: f64,
}

impl Placement {
    /// A study direction in plan space.
    pub fn vector(&self, v: [f64; 3]) -> Vec3 {
        let (s, c) = self.yaw_deg.to_radians().sin_cos();
        // Roblox's turn about Y maps (x, z) to (x c + z s, -x s + z c); plan y is -Z.
        Vec3::new(v[0] * c + v[2] * s, v[0] * s - v[2] * c, v[1])
    }

    /// A study point in plan space.
    pub fn point(&self, p: [f64; 3]) -> Vec3 {
        let [cx, cy] = self.centre;
        self.vector(p) + Vec3::new(cx, cy, 0.0)
    }
}
