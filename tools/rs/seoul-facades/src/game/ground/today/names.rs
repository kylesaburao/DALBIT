//! The part names today's lobby rows carry (the page's `PartNames`, written by `seoul_towers_layout.py`,
//! `seoul_towers_lobby_design.py` and `seoul_below_heads.py`): one table, so a row keeps its name as the `&'static str`
//! a [`crate::game::GameRow`] holds, and a name the pages gain that the table lacks is an error, never dropped.

use crate::names::named_enum;

named_enum! {
    /// A part name on one of today's lobby rows.
    pub enum PartName {
        /// The below-street stair well's guard glass.
        GuardGlass => "GuardGlass",
        /// Its rail.
        GuardRail => "GuardRail",
        /// Its shoe.
        GuardShoe => "GuardShoe",
        /// The stair's landing trim.
        LandingTrim => "LandingTrim",
        /// A lift door.
        LiftDoor => "LiftDoor",
        /// A lift door's spot carrier.
        LiftDoorSpot => "LiftDoorSpot",
        /// The lift hall's ceiling.
        LiftHallCeiling => "LiftHallCeiling",
        /// A lift hall panel.
        LiftHallPanel => "LiftHallPanel",
        /// A lift hall glow slot.
        LiftHallSlot => "LiftHallSlot",
        /// The lift hall's wainscot.
        LiftHallWainscot => "LiftHallWainscot",
        /// The lift hall's zone (`N_ZONE`): its far side is the hall's mouth.
        LiftHallZone => "LiftHallZone",
        /// The infill over a lift door's head.
        LiftHeadInfill => "LiftHeadInfill",
        /// A seam on the lift wall.
        LiftSeam => "LiftSeam",
        /// A lift door's sill.
        LiftSill => "LiftSill",
        /// The lift hall's ceiling slab (`N_CEILING`): its top is the lift hall's head.
        LobbyCeiling => "LobbyCeiling",
        /// A lobby wall.
        LobbyWall => "LobbyWall",
        /// A lounge seat.
        LoungeSeat => "LoungeSeat",
        /// The service lift's door.
        ServiceLiftDoor => "ServiceLiftDoor",
        /// A shaft wall.
        ShaftWall => "ShaftWall",
    }
}
