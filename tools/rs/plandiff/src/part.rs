//! A plan's part as the diff sees it: its element, solid kind, frame, size, finish and flags. A generator's adapter
//! turns its rows into these (Seoul's lives in `seoul-core`); nothing here knows a generator's encoding.

use geom::{Frame, RowAngles, Vec3};

/// The solid kinds a part row builds (Roblox's part shapes, as `geom::solid` models them).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Shape {
    /// An oriented box (`geom::solid::Block`).
    Block,
    /// A WedgePart (`geom::solid::Wedge`).
    Wedge,
    /// Roblox's cylinder: its axis the local `u` (`sx` long), its diameter `min(sy, sz)` (`geom::solid::Cylinder`).
    Cylinder,
    /// A ball `sx` across.
    Ball,
    /// A ring: a cylinder (as [`Shape::Cylinder`]) less a coaxial bore, built as one union; matched by its outer
    /// cylinder.
    Ring,
}

impl Shape {
    /// The shape's name in the report and the CSV.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Block => "block",
            Self::Wedge => "wedge",
            Self::Cylinder => "cylinder",
            Self::Ball => "ball",
            Self::Ring => "ring",
        }
    }
}

/// One part of a plan.
#[derive(Clone, Debug, PartialEq)]
pub struct Part {
    /// The element it belongs to: parts are matched only inside their element.
    pub element: String,
    /// Its solid kind.
    pub shape: Shape,
    /// Its frame: the position is the part's centre, the rotation's columns its local `u`, `v` and `w` axes
    /// (`geom::frame`'s convention, which a row's yaw, pitch and roll build).
    pub frame: Frame,
    /// Its size `(sx, sy, sz)` along `u`, `v` and `w`.
    pub size: Vec3,
    /// Its finish: parts only match parts of the same finish.
    pub finish: String,
    /// Its flags, as the generator writes them (the join only joins parts with the same flags).
    pub flags: String,
}

impl Part {
    /// A part from a row's centre, size and angles (`geom::Frame::from_row`).
    #[must_use]
    pub fn from_row(
        element: impl Into<String>,
        shape: Shape,
        centre: Vec3,
        size: Vec3,
        angles: RowAngles,
        finish: impl Into<String>,
        flags: impl Into<String>,
    ) -> Self {
        Self {
            element: element.into(),
            shape,
            frame: Frame::from_row(centre, angles),
            size,
            finish: finish.into(),
            flags: flags.into(),
        }
    }

    /// The part's centre.
    #[must_use]
    pub fn centre(&self) -> Vec3 {
        self.frame.position
    }
}
