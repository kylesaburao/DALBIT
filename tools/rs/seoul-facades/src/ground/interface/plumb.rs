//! [`PlumbBox`]: a box standing plumb (turned about z only), the one shape the interface band's ported rows take, as
//! the Python writes it (`rows.box(cx, cy, (z0 + z1) / 2, along, across, z1 - z0, yaw)`), with its row and its solid.

use geom::pymath::degrees;
use geom::solid::Prism;
use geom::{Solid, Vec2, Vec3};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::error::Result;
use crate::lower::row::PartRow;
use crate::study::PieceTag;

/// Halves a size.
const HALF: f64 = 2.0;

/// A plumb box: its plan centre, its size along its yaw and across it, its foot and top, and its yaw.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlumbBox {
    /// The plan centre.
    pub centre: Vec2,
    /// The size along the yaw's direction.
    pub along: f64,
    /// The size across it.
    pub across: f64,
    /// The foot.
    pub z0: f64,
    /// The top.
    pub z1: f64,
    /// The yaw, plan degrees.
    pub yaw: f64,
}

impl PlumbBox {
    /// The box `along` long in the plan direction `dir` (not unit) about `centre`, `across` wide, from `z0` to `z1`
    /// (`seoul_towers_layout.box_at`: the yaw is `dir`'s angle).
    #[must_use]
    pub fn along_dir(centre: Vec2, dir: Vec2, along: f64, across: f64, z0: f64, z1: f64) -> Self {
        Self {
            centre,
            along,
            across,
            z0,
            z1,
            yaw: degrees(dir.y.atan2(dir.x)),
        }
    }

    /// Its row in `finish`, standing for `tag`.
    #[must_use]
    pub fn row(&self, finish: &FinishKey, tag: PieceTag) -> PartRow {
        PartRow {
            shape: Shape::Box,
            centre: self.centre.at_z((self.z0 + self.z1) / HALF),
            size: Vec3::new(self.along, self.across, self.z1 - self.z0),
            angles: [self.yaw, 0.0, 0.0],
            finish: finish.clone(),
            tag,
        }
    }

    /// Its plan corners, counter-clockwise.
    #[must_use]
    pub fn corners(&self) -> [Vec2; 4] {
        let r = self.yaw.to_radians();
        let u = Vec2::new(r.cos(), r.sin()) * (self.along / HALF);
        let v = Vec2::new(-r.sin(), r.cos()) * (self.across / HALF);
        let c = self.centre;
        [c - u - v, c + u - v, c + u + v, c - u + v]
    }

    /// Its volume.
    pub fn solid(&self) -> Result<Solid> {
        Ok(Solid::Prism(Prism::new(&self.corners(), self.z0, self.z1)?))
    }
}
