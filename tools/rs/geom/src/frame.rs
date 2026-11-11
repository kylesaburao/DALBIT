//! A part row's rigid frame in plan space, built exactly as rows.md's transform builds the part
//! (`docs/detail-notes/seoul/rows.md` "The exact transform"; `SeoulRows.luau` `frame()`):
//!
//! `CFrame = CFrame.new(Kit.world(cx, cy, z)) * Kit.yaw(yaw) * CFrame.Angles(0, 0, pitch) * CFrame.Angles(roll, 0, 0)`
//!
//! `Kit.world(x, y, z)` is world `(x, Y0 + z, -y)` and `Kit.yaw(deg)` is `CFrame.Angles(0, rad(deg), 0)`
//! (`studio/build/Kit.luau`). The kernel works in plan space (x east, y north, z up) and leaves out `Y0`, so the
//! world-to-plan map is `P: (x, y, z) -> (x, -z, y)` and the frame's rotation is `P * Ry(yaw) * Rz(pitch) * Rx(roll)
//! * P^T`, Roblox's right-handed axis rotations ([`Mat3::rotation_x`] and the rest).
//!
//! **Local axes.** A frame's local axes here are the row's plan-local axes: `u` along `sx`, `v` along `sy`, `w` along
//! `sz` (up before tilt), so a part's half-sizes are `(sx, sy, sz) / 2` on `(u, v, w)`. They are Roblox's local
//! `(X, -Z, Y)` (the part's Size is `(sx, sz, sy)`), and `u x v = w`. In plan terms the rotation is
//! `Rz(yaw) * Ry(-pitch) * Rx(roll)`: yaw turns counter-clockwise from plan +x, positive pitch lifts the `+u` end, and
//! positive roll tips `+v` up toward `+w`.

use crate::error::{GeomError, Result};
use crate::mat3::Mat3;
use crate::pymath::{degrees, hypot};
use crate::vec::Vec3;

/// Below this, a frame's local `u` axis has no plan direction (a plumb axis): [`Frame::row_angles`] gives yaw 0 and
/// puts the turn about the vertical in roll, as `seoul_rows.member` writes a plumb member (yaw 0, pitch +-90).
pub const GIMBAL_EPS: f64 = 1e-12;

/// A row's angles in degrees: yaw, then pitch, then roll (rows.md).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct RowAngles {
    /// Counter-clockwise from plan +x, degrees.
    pub yaw: f64,
    /// About the local plan-y axis, positive lifting the local +x end, degrees.
    pub pitch: f64,
    /// About the local x axis, positive tipping local +y up, degrees.
    pub roll: f64,
}

/// A rigid frame: a position and a rotation (plan space, local axes as the module doc says).
#[derive(Clone, Copy, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Frame {
    /// The origin (a row's centre).
    pub position: Vec3,
    /// The rotation: its columns are the local `u`, `v` and `w` axes in plan space.
    pub rotation: Mat3,
}

/// The world-to-plan map `(x, y, z) -> (x, -z, y)` (the inverse of `Kit.world` without `Y0`).
fn world_to_plan() -> Mat3 {
    Mat3 {
        rows: [[1.0, 0.0, 0.0], [0.0, 0.0, -1.0], [0.0, 1.0, 0.0]],
    }
}

/// The plan rotation of a row's angles: rows.md's composition, conjugated into plan space (module doc).
#[must_use]
pub fn row_rotation(angles: RowAngles) -> Mat3 {
    let roblox = Mat3::rotation_y(angles.yaw.to_radians())
        * Mat3::rotation_z(angles.pitch.to_radians())
        * Mat3::rotation_x(angles.roll.to_radians());
    let p = world_to_plan();
    p * roblox * p.transpose()
}

/// The row angles of a plan rotation (the inverse of [`row_rotation`]): yaw in (-180, 180], pitch in [-90, 90], roll in
/// (-180, 180]. A plumb `u` axis (within [`GIMBAL_EPS`]) takes yaw 0.
#[must_use]
pub fn rotation_angles(r: &Mat3) -> RowAngles {
    let [[r00, r01, _], [r10, r11, _], [r20, r21, r22]] = r.rows;
    let run = r00.hypot(r10);
    let pitch = r20.atan2(run);
    if run > GIMBAL_EPS {
        return RowAngles {
            yaw: r10.atan2(r00).to_degrees(),
            pitch: pitch.to_degrees(),
            roll: r21.atan2(r22).to_degrees(),
        };
    }
    // Plumb: R = Ry(-pitch) * Rx(roll), whose column v is (-sin(pitch) sin(roll), cos(roll), cos(pitch) sin(roll)).
    let sign = if r20 < 0.0 { -1.0 } else { 1.0 };
    RowAngles {
        yaw: 0.0,
        pitch: pitch.to_degrees(),
        roll: (-r01 * sign).atan2(r11).to_degrees(),
    }
}

impl Frame {
    /// The frame at the origin with no turn.
    pub const IDENTITY: Self = Self {
        position: Vec3::ZERO,
        rotation: Mat3::IDENTITY,
    };

    /// A row's frame from its centre `(cx, cy, cz)` and its angles (rows.md's transform).
    #[must_use]
    pub fn from_row(position: Vec3, angles: RowAngles) -> Self {
        Self {
            position,
            rotation: row_rotation(angles),
        }
    }

    /// The frame with local `u` along `x_axis` and local `w` along `up_hint` made square to it (`v = w x u`), as
    /// `seoul_towers_rows.angles` orients a part; an error when `x_axis` has no length or `up_hint` runs along it.
    pub fn from_axes(position: Vec3, x_axis: Vec3, up_hint: Vec3) -> Result<Self> {
        let u = x_axis.normalise()?;
        let w = (up_hint - u * up_hint.dot(u)).normalise()?;
        Ok(Self {
            position,
            rotation: Mat3::from_columns(u, w.cross(u), w),
        })
    }

    /// The frame of a member from `a` to `b` as `seoul_rows.RowWriter.member` writes it: centred on the midpoint,
    /// yaw the plan angle of `b - a` (0 when plumb), pitch its rise, roll 0. Returns the frame and the length
    /// `|b - a|` (the member's `sx`); an error when `a` and `b` are the same point.
    pub fn from_member(a: Vec3, b: Vec3) -> Result<(Self, f64)> {
        let d = b - a;
        let run = hypot(d.x, d.y);
        let length = hypot(run, d.z);
        if !(length > 0.0 && length.is_finite()) {
            return Err(GeomError::ZeroLength {
                what: "Frame::from_member",
            });
        }
        let yaw = if run > 0.0 { degrees(d.y.atan2(d.x)) } else { 0.0 };
        let angles = RowAngles {
            yaw,
            pitch: degrees(d.z.atan2(run)),
            roll: 0.0,
        };
        Ok((Self::from_row(a.lerp(b, 0.5), angles), length))
    }

    /// The row angles of this frame's rotation ([`rotation_angles`]).
    #[must_use]
    pub fn row_angles(&self) -> RowAngles {
        rotation_angles(&self.rotation)
    }

    /// The local axes `[u, v, w]` in plan space.
    #[must_use]
    pub fn axes(&self) -> [Vec3; 3] {
        [
            self.rotation.column(0),
            self.rotation.column(1),
            self.rotation.column(2),
        ]
    }

    /// A local point in plan space.
    #[must_use]
    pub fn point_to_world(&self, local: Vec3) -> Vec3 {
        self.position + self.rotation * local
    }

    /// A local direction in plan space.
    #[must_use]
    pub fn direction_to_world(&self, local: Vec3) -> Vec3 {
        self.rotation * local
    }

    /// A plan point in local coordinates.
    #[must_use]
    pub fn point_to_local(&self, world: Vec3) -> Vec3 {
        self.rotation.transpose() * (world - self.position)
    }

    /// A plan direction in local coordinates.
    #[must_use]
    pub fn direction_to_local(&self, world: Vec3) -> Vec3 {
        self.rotation.transpose() * world
    }

    /// The inverse frame (plan to local).
    #[must_use]
    pub fn inverse(&self) -> Self {
        let r = self.rotation.transpose();
        Self {
            position: -(r * self.position),
            rotation: r,
        }
    }

    /// `self * local`: the frame `local` (given in this frame's coordinates) in plan space.
    #[must_use]
    pub fn compose(&self, local: &Self) -> Self {
        Self {
            position: self.point_to_world(local.position),
            rotation: self.rotation * local.rotation,
        }
    }

    /// The same rotation at another position.
    #[must_use]
    pub fn moved_to(&self, position: Vec3) -> Self {
        Self {
            position,
            rotation: self.rotation,
        }
    }
}
