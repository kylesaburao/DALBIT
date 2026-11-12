//! The `LiftLobby` model's part names and finishes, as `studio/context/seoul_towers_layout.py` names them.

use crate::Result;
use crate::game::ceiling::finish;
use seoul_core::finishes::FinishKey;

/// The part names (`seoul_towers_layout.py`'s `N_`).
pub mod name {
    /// A lift door leaf.
    pub const DOOR: &str = "LiftDoor";
    /// The seam between a door's leaves.
    pub const SEAM: &str = "LiftSeam";
    /// The infill over a lift door, to the house's door head.
    pub const INFILL: &str = "LiftHeadInfill";
    /// The lift wall's piers and heads, and the hall's returns.
    pub const WALL: &str = "LobbyWall";
    /// The slab over the hall.
    pub const CEILING: &str = "LobbyCeiling";
    /// The hall's interior zone.
    pub const ZONE: &str = "LiftHallZone";
    /// A door's sill.
    pub const SILL: &str = "LiftSill";
    /// The shaft enclosure.
    pub const SHAFT: &str = "ShaftWall";
    /// A door's downlight.
    pub const SPOT: &str = "LiftDoorSpot";
    /// The returns' wainscot.
    pub const WAINSCOT: &str = "LiftHallWainscot";
    /// The returns' panels.
    pub const PANEL: &str = "LiftHallPanel";
    /// A glowing slot in the hall's ceiling.
    pub const SLOT: &str = "LiftHallSlot";
    /// The hall ceiling's boards.
    pub const HALL_CEILING: &str = "LiftHallCeiling";
}

/// The finishes (`seoul_towers_layout.py`'s `FIN_`).
pub(super) mod fin {
    pub const BLACKSTONE: &str = "P:BlackStone";
    pub const STAINLESS: &str = "P:Stainless";
    pub const CONCRETE: &str = "P:Concrete";
    pub const WALNUT: &str = "P:Walnut";
    pub const GLOW: &str = "P:Glow";
    pub const HOOD: &str = "P:Hood";
    pub const INVISIBLE: &str = "P:Invisible";
    pub const LIFT_DOOR: &str = "K:SeoulTowers.LiftDoor";
}

/// The finishes, parsed once.
pub(super) struct Fins {
    pub(super) blackstone: FinishKey,
    pub(super) stainless: FinishKey,
    pub(super) concrete: FinishKey,
    pub(super) walnut: FinishKey,
    pub(super) glow: FinishKey,
    pub(super) hood: FinishKey,
    pub(super) invisible: FinishKey,
    pub(super) lift_door: FinishKey,
}

impl Fins {
    pub(super) fn new() -> Result<Self> {
        Ok(Self {
            blackstone: finish(fin::BLACKSTONE)?,
            stainless: finish(fin::STAINLESS)?,
            concrete: finish(fin::CONCRETE)?,
            walnut: finish(fin::WALNUT)?,
            glow: finish(fin::GLOW)?,
            hood: finish(fin::HOOD)?,
            invisible: finish(fin::INVISIBLE)?,
            lift_door: finish(fin::LIFT_DOOR)?,
        })
    }
}
