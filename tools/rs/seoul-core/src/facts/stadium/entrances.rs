//! The entrances' facts: each opening's [`Spec`] and parked [`Stack`]s (`seoul_stadium_entrances.specs`, `stacks`),
//! the `entrances` table's [`EntranceRecord`] (`_record`), a well to head ([`HeadSpec`],
//! `seoul_stadium_floor.HeadSpec`) and a [`DoorLeaf`] (intent 11 of `docs/builders/b5-rust-seoul.md`, b3's
//! `b3-65-doors` contract). Archive metres and degrees unless a field says plan studs.

use geom::Vec2;
use serde::{Deserialize, Serialize};

use crate::facts::stadium::plan::StepOff;
use crate::rows::CFrame;

/// An entrance's kind (`KIND_GRAND`, `KIND_EXIT`, `KIND_JOINT`, `seoul_stadium_entrances.py:85`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum EntranceKind {
    /// `grand`: the arrival.
    Grand,
    /// `exit`.
    Exit,
    /// `joint`.
    Joint,
}

/// One opening (`seoul_stadium_entrances.Spec`, `seoul_stadium_entrances.py:182-197`; built by `specs`, `:301`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Spec {
    /// `key`.
    pub key: String,
    /// `theta`: the archive axis, degrees.
    pub theta: f64,
    /// `source_id`.
    pub source_id: String,
    /// `kind`.
    pub kind: EntranceKind,
    /// `clear`: the clear width.
    pub clear: f64,
    /// `door_head`.
    pub door_head: f64,
    /// `t_lo`: the radial path's low side.
    pub t_lo: f64,
    /// `t_hi`: its high side.
    pub t_hi: f64,
    /// `half`: the drum's span either side of the axis.
    pub half: f64,
    /// `top`: the glazing line's top in the span.
    pub top: f64,
    /// `host`: an exit inside a joint, that joint's key ("" none).
    pub host: String,
    /// `park`: the radius the parked stacks keep inside too; `None` where the Python's is `math.inf`.
    pub park: Option<f64>,
}

/// One side's parked stack (`seoul_stadium_entrances.Stack`, `seoul_stadium_entrances.py:398-403`; `stacks`,
/// `:409`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Stack {
    /// `theta`: its axis, archive degrees.
    pub theta: f64,
    /// `length`.
    pub length: f64,
    /// `outer`: its outer face's distance from the centre along its axis.
    pub outer: f64,
}

/// An `entrances` table row (`_record`'s dict, `seoul_stadium_entrances.py:709-714`; keys `R_KEY` .. `R_WIDTH`,
/// `:103-104`): plan studs and degrees.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct EntranceRecord {
    /// `key`.
    pub key: String,
    /// `sourceId`.
    pub source_id: String,
    /// `kind`.
    pub kind: EntranceKind,
    /// `x`: the axis on the glazing radius.
    pub x: f64,
    /// `y`.
    pub y: f64,
    /// `inX`: the inward direction's x.
    pub in_x: f64,
    /// `inY`: its y.
    pub in_y: f64,
    /// `yaw`: the inward plan yaw.
    pub yaw: f64,
    /// `width`: the clear width, studs.
    pub width: f64,
}

/// The entrances' plan (`stadium.entrance_specs.main`): the 16 specs in `specs`' order, each one's two parked stacks
/// (counter-clockwise side first, `stacks`' order) and the `entrances` table.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct EntranceSpecs {
    /// The specs.
    pub specs: Vec<Spec>,
    /// Per spec, its stacks.
    pub stacks: Vec<[Stack; 2]>,
    /// The `entrances` table, in spec order.
    pub records: Vec<EntranceRecord>,
}

/// A well to head (`seoul_stadium_floor.HeadSpec`, `seoul_stadium_floor.py:182-185`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct HeadSpec {
    /// `poly`: the well, plan studs, counter-clockwise.
    pub poly: Vec<Vec2>,
    /// `step`: its step-off.
    pub step: StepOff,
}

/// One door leaf (intent 11): a child Model `DoorLeaf` of its entrance's model, built in its parked (open) pose. The
/// pivots are row CFrames, so the leaf's Models row carries them as CFrame attributes and its built pivot is
/// `open_pivot`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct DoorLeaf {
    /// `Entrance`: its entrance's key.
    pub entrance: String,
    /// `Side`: -1 or 1.
    pub side: i8,
    /// `Track`: 1 outer, 2 inner.
    pub track: u8,
    /// `OpenPivot`: the parked pose's world CFrame.
    pub open_pivot: CFrame,
    /// `ClosedPivot`: straight across the opening on the leaf's own track plane.
    pub closed_pivot: CFrame,
}
