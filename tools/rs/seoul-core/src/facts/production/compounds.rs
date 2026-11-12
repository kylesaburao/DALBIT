//! The compounds' facts: [`CompoundIndex`] (each compound member's compound and shift, replacing the Python's `_role`
//! and `_by_compound` re-scans), [`RiserBox`] (`seoul_production_risers.py:118`, read by the Stadium's openings and
//! Below) and [`CompoundRow`] (a `Compounds` row, `seoul_production.py:560`) with its parts. Boxes and beams are the
//! Python's `_box` and `_beam` shapes ([`RigBox`], [`RigBar`]). Plan studs, z above the street, plan yaws in degrees.

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::facts::peers::{RigBar, RigBox};

/// One compound member: an archive object of a `PRODUCTION_ROLES` role (`seoul_production.py:110`), the compound whose
/// plinth is nearest it and the plan y it moves by (`COMPOUND_SHIFT_Y`, `seoul_production.py:204`; 0 for an unmoved
/// compound).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CompoundMember {
    /// Its archive id.
    pub id: String,
    /// Its archive role.
    pub role: String,
    /// Its compound (the nearest plinth's `tower_index`, 1 to 8).
    pub compound: u32,
    /// The plan y it moves by, studs (applied to its `MOVED_KEYS` points, `seoul_production.py:205`).
    pub shift_y: f64,
}

/// Every compound member, in the archive's order by role (`PRODUCTION_ROLES`' order, then the archive's).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct CompoundIndex {
    /// The members.
    pub members: Vec<CompoundMember>,
}

/// A compound's service riser (`riser_boxes`' row `{Index, Id, SourceObjectId, C, S, Yaw}`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RiserBox {
    /// Its compound.
    pub index: u32,
    /// Its house id (`RISER_ID`).
    pub id: String,
    /// The archive's production shaft it stands for.
    pub source_object_id: String,
    /// Its centre.
    pub c: Vec3,
    /// Its size along its own axes, x along `yaw`.
    pub s: Vec3,
    /// Its plan yaw.
    pub yaw: f64,
}

/// A compound's gate (`_gate`, `seoul_production.py:483`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Gate {
    /// Its house id (`GATE_ID`).
    pub id: String,
    /// The hinge post's top.
    pub hinge: Vec3,
    /// The gap between the fence's free ends.
    pub gap: f64,
    /// The leaf's width (the gap less `GATE_CLEARANCE` each side).
    pub width: f64,
    /// The leaf's height.
    pub height: f64,
    /// The closed leaf's plan yaw.
    pub closed_yaw: f64,
    /// The open leaf's plan yaw (a quarter turn outward).
    pub open_yaw: f64,
}

/// A cabinet's kind (`CABINET_KIND`, `seoul_production.py:127`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum CabinetKind {
    /// A distribution cabinet.
    Distribution,
    /// A network cabinet.
    Network,
    /// A haze cabinet.
    Haze,
}

impl CabinetKind {
    /// The kind's name as the table writes it.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Distribution => "Distribution",
            Self::Network => "Network",
            Self::Haze => "Haze",
        }
    }
}

/// A cabinet: its box and kind.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Cabinet {
    /// Its box.
    pub row: RigBox,
    /// Its kind.
    pub kind: CabinetKind,
}

/// A speaker module of a pylon's line array or a central PA hang: its box, its place from the top and its aim.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ArrayModule {
    /// Its box.
    pub row: RigBox,
    /// Its place (a pylon's `array_index`, a hang's from 1 at the top).
    pub index: u32,
    /// Its plan aim, degrees.
    pub aim: f64,
}

/// A pylon's ladder.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Ladder {
    /// The stiles.
    pub stiles: Vec<RigBar>,
    /// The rungs.
    pub rungs: Vec<RigBar>,
}

/// A pylon's line array.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PylonArray {
    /// Its hanger.
    pub hanger: RigBar,
    /// Its suspension.
    pub suspension: RigBar,
    /// Its modules, by `array_index`.
    pub modules: Vec<ArrayModule>,
}

/// A compound's pylon (`_pylon`, `seoul_production.py:541`); each list by archive id.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Pylon {
    /// The columns.
    pub columns: Vec<RigBar>,
    /// The horizontals.
    pub horizontals: Vec<RigBar>,
    /// The diagonals.
    pub diagonals: Vec<RigBar>,
    /// The cap.
    pub cap: RigBox,
    /// The ladder.
    pub ladder: Ladder,
    /// The service platforms.
    pub platforms: Vec<RigBox>,
    /// The safety guards.
    pub guards: Vec<RigBar>,
    /// The vertical cable tray.
    pub tray: RigBox,
    /// The line array.
    pub array: PylonArray,
}

/// One `Compounds` row (`_compounds`, `seoul_production.py:560`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CompoundRow {
    /// Its compound (the plinth's `tower_index`).
    pub index: u32,
    /// The plinth's archive id.
    pub id: String,
    /// The plinth's centre.
    pub centre: Vec3,
    /// The plinth's plan yaw.
    pub yaw: f64,
    /// The plinth's archive azimuth, degrees.
    pub azimuth: f64,
    /// The founded pad.
    pub pad: RigBox,
    /// The plinth.
    pub plinth: RigBox,
    /// The fence panels, by id.
    pub fences: Vec<RigBar>,
    /// The gate.
    pub gate: Gate,
    /// The cabinets, kind by kind in `CABINET_KIND`'s order.
    pub cabinets: Vec<Cabinet>,
    /// The service riser.
    pub riser: RiserBox,
    /// The pylon.
    pub pylon: Pylon,
}
