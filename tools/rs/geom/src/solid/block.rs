//! The two flat-faced part shapes: [`Block`] (a box row) and [`Wedge`] (a wedge row, Roblox's WedgePart).
//!
//! Both are a frame and a size `(sx, sy, sz)` on the frame's plan-local axes `(u, v, w)` (`crate::frame`), the row's own
//! numbers. A wedge's shape is rows.md's ("The exact transform"; `seoul_rows.corners`): its full-height rectangular
//! face at Roblox local +Z, which is plan-local `v = -sy/2`, and its slope falling from that face's top edge to the
//! bottom edge at Roblox local -Z, plan-local `v = +sy/2, w = -sz/2`.

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result, non_negative, positive};
use crate::frame::Frame;
use crate::lattice::{snap_frame, snap_vec3};
use crate::solid::polyhedron::Polyhedron;
use crate::vec::Vec3;

/// A box corner's index bit for `+u` (else `-u`); the `v` and `w` bits follow.
const BIT_U: usize = 1;
/// The `+v` bit.
const BIT_V: usize = 2;
/// The `+w` bit.
const BIT_W: usize = 4;
/// A box's corner count.
const BOX_CORNERS: usize = 8;
/// A box's faces, each a cycle of corner indices (bits [`BIT_U`], [`BIT_V`], [`BIT_W`]).
const BOX_FACES: [[usize; 4]; 6] = [
    [0, 2, 6, 4],
    [1, 3, 7, 5],
    [0, 1, 5, 4],
    [2, 3, 7, 6],
    [0, 1, 3, 2],
    [4, 5, 7, 6],
];
/// A wedge's corners as half-size signs on `(u, v, w)`: the full-height face's four (`v = -1`), then the bottom
/// edge's two (`v = +1, w = -1`), as `seoul_rows.corners` lists them.
const WEDGE_SIGNS: [[f64; 3]; 6] = [
    [-1.0, -1.0, -1.0],
    [1.0, -1.0, -1.0],
    [-1.0, -1.0, 1.0],
    [1.0, -1.0, 1.0],
    [-1.0, 1.0, -1.0],
    [1.0, 1.0, -1.0],
];

/// Validated sizes: every part finite and above zero.
fn checked_size(what: &'static str, size: Vec3) -> Result<Vec3> {
    Ok(Vec3::new(
        positive(what, size.x)?,
        positive(what, size.y)?,
        positive(what, size.z)?,
    ))
}

/// Validated frames: position and rotation finite.
fn checked_frame(what: &'static str, frame: Frame) -> Result<Frame> {
    let finite = frame.position.is_finite() && frame.axes().iter().all(|a| a.is_finite());
    if finite {
        Ok(frame)
    } else {
        Err(GeomError::NonFinite { what })
    }
}

/// An oriented box: a part row's frame and size.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Block {
    frame: Frame,
    size: Vec3,
}

impl Block {
    /// The box with this frame and size `(sx, sy, sz)`; an error when a size isn't positive or a value isn't finite.
    pub fn new(frame: Frame, size: Vec3) -> Result<Self> {
        Ok(Self {
            frame: checked_frame("Block::new", frame)?,
            size: checked_size("Block::new", size)?,
        })
    }

    /// A member from `a` to `b`, `width` across (sy) and `height` up (sz), as `seoul_rows.RowWriter.member` writes it
    /// ([`Frame::from_member`]).
    pub fn member(a: Vec3, b: Vec3, width: f64, height: f64) -> Result<Self> {
        let (frame, length) = Frame::from_member(a, b)?;
        Self::new(frame, Vec3::new(length, width, height))
    }

    /// The frame.
    #[must_use]
    pub fn frame(&self) -> &Frame {
        &self.frame
    }

    /// The size `(sx, sy, sz)`.
    #[must_use]
    pub fn size(&self) -> Vec3 {
        self.size
    }

    /// Half the size.
    #[must_use]
    pub fn half(&self) -> Vec3 {
        self.size * 0.5
    }

    /// The box as it ships: frame and size on the lattice.
    pub fn snapped(&self) -> Result<Self> {
        Self::new(snap_frame(&self.frame)?, snap_vec3(self.size)?)
    }

    /// The eight corners in plan space, corner `i` at `+u` when `i & 1`, `+v` when `i & 2`, `+w` when `i & 4`.
    #[must_use]
    pub fn corners(&self) -> Vec<Vec3> {
        let h = self.half();
        (0..BOX_CORNERS)
            .map(|i| {
                let s = |bit: usize, half: f64| if i & bit == 0 { -half } else { half };
                self.frame
                    .point_to_world(Vec3::new(s(BIT_U, h.x), s(BIT_V, h.y), s(BIT_W, h.z)))
            })
            .collect()
    }

    /// The point furthest along `dir`.
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let d = self.frame.direction_to_local(dir);
        let h = self.half();
        let s = |c: f64, half: f64| if c < 0.0 { -half } else { half };
        self.frame
            .point_to_world(Vec3::new(s(d.x, h.x), s(d.y, h.y), s(d.z, h.z)))
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        Aabb3::from_points(&self.corners())
    }

    /// The box as a polyhedron.
    pub fn polyhedron(&self) -> Result<Polyhedron> {
        Polyhedron::from_faces(self.corners(), &BOX_FACES.map(|f| f.to_vec()))
    }

    /// The box grown by `clearance` on every half-size (a superset of the box grown by a ball of that radius).
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        let grow = Vec3::new(1.0, 1.0, 1.0) * (2.0 * non_negative("Block::inflate", clearance)?);
        Self::new(self.frame, self.size + grow)
    }
}

/// A wedge (Roblox's WedgePart): a frame and a size `(sx, sy, sz)`, shaped as the module doc says.
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Wedge {
    frame: Frame,
    size: Vec3,
}

impl Wedge {
    /// The wedge with this frame and size; an error when a size isn't positive or a value isn't finite.
    pub fn new(frame: Frame, size: Vec3) -> Result<Self> {
        Ok(Self {
            frame: checked_frame("Wedge::new", frame)?,
            size: checked_size("Wedge::new", size)?,
        })
    }

    /// The frame.
    #[must_use]
    pub fn frame(&self) -> &Frame {
        &self.frame
    }

    /// The size `(sx, sy, sz)`.
    #[must_use]
    pub fn size(&self) -> Vec3 {
        self.size
    }

    /// The wedge as it ships: frame and size on the lattice.
    pub fn snapped(&self) -> Result<Self> {
        Self::new(snap_frame(&self.frame)?, snap_vec3(self.size)?)
    }

    /// The six corners in plan space: the full-height face's four, then the bottom edge's two ([`WEDGE_SIGNS`]).
    #[must_use]
    pub fn corners(&self) -> Vec<Vec3> {
        let h = self.size * 0.5;
        WEDGE_SIGNS
            .iter()
            .map(|s| self.frame.point_to_world(Vec3::new(s[0] * h.x, s[1] * h.y, s[2] * h.z)))
            .collect()
    }

    /// The point furthest along `dir` (the first such corner on a tie).
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let corners = self.corners();
        let mut best = self.frame.position;
        let mut reach = f64::NEG_INFINITY;
        for c in corners {
            if c.dot(dir) > reach {
                reach = c.dot(dir);
                best = c;
            }
        }
        best
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        Aabb3::from_points(&self.corners())
    }

    /// The wedge as a polyhedron: the full-height face, the bottom, the slope and the two triangular ends.
    pub fn polyhedron(&self) -> Result<Polyhedron> {
        let faces = [
            vec![0, 1, 3, 2],
            vec![0, 1, 5, 4],
            vec![2, 3, 5, 4],
            vec![0, 2, 4],
            vec![1, 3, 5],
        ];
        Polyhedron::from_faces(self.corners(), &faces)
    }
}
