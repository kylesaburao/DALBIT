//! One part of the skin's plan (`seoul_roof_skin.SkinPart`), its kind and tag, and the two ways a plate makes one: a
//! box over a range of its coordinates ([`plate_box`]) and a right-angled wedge ([`wedge`]).

use geom::solid::{Block, Cylinder, Wedge};
use geom::{Frame, Solid, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use crate::error::RoofError;
use crate::names::rows::{component, course_id, numbered_id, source};
use crate::skin::plate::{Plate, Xz};

/// A part's kind (`KINDS`, `seoul_roof_skin.py:101`), its Meta component.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PartKind {
    /// A shingle plate.
    Shingle,
    /// A shingle's end wedge, taper or corner fill.
    End,
    /// A raised tile (trim).
    Raised,
    /// A spine cap piece.
    Cap,
    /// The crown cap.
    Crown,
    /// A crest seam's joint strip, in its tower's accent metal (decor).
    CrestSeam(TowerKey),
}

impl PartKind {
    /// Its component name.
    #[must_use]
    pub const fn component(self) -> &'static str {
        match self {
            Self::Shingle => component::SHINGLE,
            Self::End => component::SHINGLE_END,
            Self::Raised => component::RAISED_TILE,
            Self::Cap => component::SPINE_CAP,
            Self::Crown => component::CROWN_CAP,
            Self::CrestSeam(_) => component::CREST_SEAM,
        }
    }

    /// Whether it is structural (locked, walkable): all but the raised tiles (`STRUCTURAL_KINDS`) and
    /// the crest seams' strips (trim; SKY GATE's accent is brass, never structural).
    #[must_use]
    pub const fn structural(self) -> bool {
        !matches!(self, Self::Raised | Self::CrestSeam(_))
    }
}

/// A part's shape.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Shape {
    /// A box.
    Box,
    /// A wedge.
    Wedge,
    /// A cylinder (the crown).
    Cylinder,
}

/// The strip a part belongs to (its Meta's source id).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, serde::Serialize, serde::Deserialize)]
pub enum StripId {
    /// `house.roof.skin_course.<n:04>`.
    Course(u32),
    /// `house.roof.spine_cap.<n:03>`.
    Cap(u32),
    /// `house.roof.crown_cap.001`.
    Crown,
}

impl StripId {
    /// Its sourceId.
    #[must_use]
    pub fn source_id(self) -> String {
        match self {
            Self::Course(n) => course_id(n),
            Self::Cap(n) => numbered_id(source::SPINE_CAP, n),
            Self::Crown => numbered_id(source::CROWN_CAP, CROWN_NUMBER),
        }
    }
}

/// The crown cap's number in its sourceId (`SOURCE_CROWN`, `seoul_roof_skin.py:100`).
const CROWN_NUMBER: u32 = 1;

/// A part's tag: its strip, lobe, course and cell (None where it has none).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Tag {
    /// The strip.
    pub strip: StripId,
    /// The lobe.
    pub lobe: Option<usize>,
    /// The lobe-local course (its ray in the course pencil).
    pub course: Option<i64>,
    /// The cell (its head ray).
    pub cell: Option<i64>,
}

/// One part: its kind, shape, centre, size (sx along its local x, sy across, sz up, the row's order), its local x and
/// up in plan, and its tag.
#[derive(Clone, Debug, PartialEq)]
pub struct SkinPart {
    /// Its kind.
    pub kind: PartKind,
    /// Its shape.
    pub shape: Shape,
    /// Its centre.
    pub centre: Vec3,
    /// Its size.
    pub size: Vec3,
    /// Its local x.
    pub x_axis: Vec3,
    /// Its local up.
    pub y_axis: Vec3,
    /// Its tag.
    pub tag: Tag,
}

/// `_box(out, kind, pl, xs, zs, t, up, tag)`: the plate's box over x `xs` and z `zs`, t thick, its mid-plane `up` over
/// the plate's; None when a side is under `wedge_min`.
#[must_use]
pub fn plate_box(
    kind: PartKind,
    pl: &Plate,
    xs: (f64, f64),
    zs: (f64, f64),
    t: (f64, f64),
    tag: &Tag,
    wedge_min: f64,
) -> Option<SkinPart> {
    let (thick, up) = t;
    let size = Vec3::new((xs.1 - xs.0).abs(), (zs.1 - zs.0).abs(), thick);
    if size.x.min(size.y).min(size.z) < wedge_min {
        return None;
    }
    let centre = pl.at(Xz::new((xs.0 + xs.1) / 2.0, (zs.0 + zs.1) / 2.0)) + pl.y * up;
    Some(SkinPart {
        kind,
        shape: Shape::Box,
        centre,
        size,
        x_axis: pl.x,
        y_axis: pl.y,
        tag: tag.clone(),
    })
}

/// `_wedge(pl, c, p, q, t, tag)`: the plate's right triangle with the right angle at c and legs to p and q (plate
/// coordinates) as a wedge row: its local x the plate's up, its local up along one leg and its across back along the
/// other, right-handed; None when a leg is under `wedge_min`.
#[must_use]
pub fn wedge(pl: &Plate, c: Xz, p: Xz, q: Xz, t: f64, tag: &Tag, wedge_min: f64) -> Option<SkinPart> {
    let (cc, mut pp, mut qq) = (pl.at(c), pl.at(p), pl.at(q));
    let (mut lp, mut lq) = (cc.distance(pp), cc.distance(qq));
    if lp < wedge_min || lq < wedge_min {
        return None;
    }
    let mut ly = (pp - cc).normalise().ok()?;
    let mut lz = (cc - qq).normalise().ok()?;
    if pl.y.cross(ly).dot(lz) < 0.0 {
        std::mem::swap(&mut pp, &mut qq);
        std::mem::swap(&mut lp, &mut lq);
        ly = (pp - cc).normalise().ok()?;
        lz = (cc - qq).normalise().ok()?;
    }
    Some(SkinPart {
        kind: PartKind::End,
        shape: Shape::Wedge,
        centre: cc + ly * (lp / 2.0) - lz * (lq / 2.0),
        size: Vec3::new(t, lq, lp),
        x_axis: pl.y,
        y_axis: ly,
        tag: tag.clone(),
    })
}

impl SkinPart {
    /// Its solid as written: a box or a wedge on its frame (local x its x axis, up its y axis), or the crown's
    /// cylinder along its x axis.
    pub fn solid(&self) -> Result<Solid, RoofError> {
        let frame = Frame::from_axes(self.centre, self.x_axis, self.y_axis)?;
        Ok(match self.shape {
            Shape::Box => Solid::Block(Block::new(frame, self.size)?),
            Shape::Wedge => Solid::Wedge(Wedge::new(frame, self.size)?),
            Shape::Cylinder => Solid::Cylinder(Cylinder::new(frame, self.size.x, self.size.y / 2.0)?),
        })
    }
}
