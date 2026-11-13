//! The hall's frame ([`StudyFrame`]): the plan's zones are drawn in the tower's study frame (x, z, +z toward the
//! stadium, heights above the street), and pieces take plan coordinates with a counter-clockwise yaw
//! ([`Frame`]). The one conversion between them is the inputs' placement ([`Placement::point`] and
//! [`Placement::vector`], as `game::ground` places its own points). That map is a reflection, so a piece is never
//! mirrored through it: its frame is turned so its front faces the plan direction of its study facing.

use geom::Vec3;

use super::layout::Rect;
use crate::game::fitout::pieces::Frame;
use crate::lower::Placement;
use crate::lower::solid::{Solid, cuboid};

/// The study frame's floor: the hall's floor top (heights above the street).
pub const FLOOR: f64 = 0.0;
/// Study +x.
pub const STUDY_X: [f64; 2] = [1.0, 0.0];
/// Study -z: with study +x, a right-handed pair in plan (the placement is a reflection), so up is their cross.
pub const STUDY_MINUS_Z: [f64; 2] = [0.0, -1.0];
/// Study +z.
const STUDY_Z: [f64; 2] = [0.0, 1.0];
/// Half: a middle.
const HALF: f64 = 0.5;

/// The tower's study frame in plan, from the inputs' placement.
#[derive(Clone, Copy, Debug)]
pub struct StudyFrame<'a> {
    /// The placement.
    place: &'a Placement,
}

impl<'a> StudyFrame<'a> {
    /// The frame of `place`.
    pub fn new(place: &'a Placement) -> Self {
        Self { place }
    }

    /// The plan point of study (x, z) at height `h`.
    pub fn point(&self, at: [f64; 2], h: f64) -> Vec3 {
        self.place.point([at[0], h, at[1]])
    }

    /// The plan direction of the study direction `d` (x, z).
    pub fn dir(&self, d: [f64; 2]) -> Vec3 {
        self.place.vector([d[0], 0.0, d[1]])
    }

    /// The study point (x, z) and height of plan point `p` ([`Self::point`]'s inverse): its offset from the tower's
    /// axis along the plan directions of study x and z, which the placement keeps square and unit.
    pub fn study(&self, p: Vec3) -> ([f64; 2], f64) {
        let [cx, cy] = self.place.centre;
        let offset = Vec3::new(p.x - cx, p.y - cy, 0.0);
        let along = |d: [f64; 2]| offset.dot(self.dir(d));
        ([along(STUDY_X), along(STUDY_Z)], p.z)
    }

    /// A piece's frame at study (x, z) on the floor at height `h`, its front (local y) facing the study direction
    /// `facing`.
    pub fn piece(&self, at: [f64; 2], facing: [f64; 2], h: f64) -> Frame {
        let d = self.dir(facing);
        // Frame::y is (-sin yaw, cos yaw).
        Frame {
            origin: self.point(at, h),
            yaw: (-d.x).atan2(d.y).to_degrees(),
        }
    }

    /// The box over study rect `r` from height `z[0]` to `z[1]`, square to the study's axes (as the lowering's boxes:
    /// `u` along study x, `v` along study -z, `w` up).
    pub fn study_box(&self, r: &Rect, z: [f64; 2]) -> Solid {
        let [cx, cz] = r.centre();
        let centre = self.point([cx, cz], (z[0] + z[1]) * HALF);
        cuboid(
            centre,
            self.dir(STUDY_X),
            self.dir(STUDY_MINUS_Z),
            [r.width(), r.depth(), z[1] - z[0]],
        )
    }
}
