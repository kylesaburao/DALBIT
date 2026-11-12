//! The typed rows: [`Part`], [`Model`] and [`Meta`], element-local (strings as values, references as [`Ref`]s),
//! every number on the geom lattice.

use geom::Milli;
use serde::{Deserialize, Serialize};

use crate::rows::detail::LevelOfDetail;
use crate::rows::value::{AttrValue, CFrame, Finish, Flags, Ref, Shape, Stream, milli_array};

/// The angle columns' positions in [`Part::angles`].
pub const YAW: usize = 0;
/// Pitch.
pub const PITCH: usize = 1;
/// Roll.
pub const ROLL: usize = 2;

/// One Parts row {shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model}.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Part {
    /// The shape.
    pub shape: Shape,
    /// The centre (cx, cy, cz), plan studs, z above the street.
    #[serde(with = "milli_array")]
    pub centre: [Milli; 3],
    /// The size (sx, sy, sz) in the part's own axes.
    #[serde(with = "milli_array")]
    pub size: [Milli; 3],
    /// Yaw, pitch and roll, degrees ([`YAW`], [`PITCH`], [`ROLL`]).
    #[serde(with = "milli_array")]
    pub angles: [Milli; 3],
    /// The finish key.
    pub finish: Finish,
    /// The element's Meta row, from 1; 0 for none.
    pub meta: u32,
    /// The flags.
    pub flags: Flags,
    /// The Models row; [`Ref::None`] for the section's own model.
    pub model: Ref,
}

impl Part {
    /// The centre as f64.
    #[must_use]
    pub fn centre_f64(&self) -> [f64; 3] {
        self.centre.map(Milli::to_f64)
    }

    /// The size as f64.
    #[must_use]
    pub fn size_f64(&self) -> [f64; 3] {
        self.size.map(Milli::to_f64)
    }

    /// The angles as f64 degrees.
    #[must_use]
    pub fn angles_f64(&self) -> [f64; 3] {
        self.angles.map(Milli::to_f64)
    }
}

/// One Meta row {sourceId, group, component, placement}: the attributes SourceObjectId, SemanticGroup,
/// ComponentType and PlacementGroup.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Meta {
    /// sourceId.
    pub source_id: String,
    /// group.
    pub group: String,
    /// component.
    pub component: String,
    /// placement.
    pub placement: String,
}

/// A model's pivot: the attribute it is set to and its CFrame {x, y, z, yaw, pitch, roll}.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Pivot {
    /// The attribute's name.
    pub attr: String,
    /// The place.
    #[serde(with = "milli_array")]
    pub place: [Milli; 6],
}

/// One Models row {name, parent, stream, attrs, tags, pivotAttr, pivot, levelOfDetail, worldPivot}.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Model {
    /// The name.
    pub name: String,
    /// The parent; [`Ref::None`] for the section's model.
    pub parent: Ref,
    /// The stream mode.
    pub stream: Stream,
    /// The attributes, in order.
    pub attrs: Vec<(String, AttrValue)>,
    /// The tags, in order.
    pub tags: Vec<String>,
    /// The pivot attribute, when it has one (pivotAttr set to a CFrame).
    pub pivot: Option<Pivot>,
    /// The level of detail, when it sets one; `None` leaves Roblox's default.
    pub level_of_detail: Option<LevelOfDetail>,
    /// The world pivot (Roblox's `Model.WorldPivot`), when it sets one; `None` leaves the builder's default.
    pub world_pivot: Option<CFrame>,
}
