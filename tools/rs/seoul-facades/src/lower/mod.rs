//! Stage 2, the lowering (the plan's sections 3 and 5): a total map from study pieces to game rows. Every piece has one
//! [`MapOutcome`]: lowered to rows, replaced by a named game object, cut by a keep-out, or a listed conflict for the
//! user. An unmapped piece is an error, never a skip. Wave 2 fills the map; this module holds its outcome types.

use crate::names::{game_object, keep_out, named_enum, question};

/// What became of one study piece.
#[derive(Clone, Copy, Debug, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum MapOutcome {
    /// Lowered to game rows (the section 5 rule of its family).
    Rows,
    /// Replaced by a named game object (section 6).
    Replaced(GameObject),
    /// Cut by a keep-out (section 9), the cut recorded in the map report.
    Cut(KeepOutClass),
    /// A conflict with the place, listed for the user (section 13b).
    Conflict(QuestionId),
}

named_enum! {
    /// A game object that replaces study pieces ([`game_object`]'s names).
    pub enum GameObject {
        /// A tree for a study `tree()` blob.
        Tree => game_object::TREE,
        /// One of the Sky Garden's plants or rocks for a park blob.
        SkyGardenPlant => game_object::SKY_GARDEN_PLANT,
        /// An umbrella for a park canopy blob.
        Umbrella => game_object::UMBRELLA,
        /// A seal with the tower's name for the study's white grid.
        Seal => game_object::SEAL,
    }
}

named_enum! {
    /// A keep-out class ([`keep_out`]'s names).
    pub enum KeepOutClass {
        /// The stadium drum's outer line.
        StadiumDrumWall => keep_out::STADIUM_DRUM_WALL,
        /// The Roof's skin.
        StadiumRoofSkin => keep_out::STADIUM_ROOF_SKIN,
        /// Production's rig clearance.
        StadiumRigClearance => keep_out::STADIUM_RIG_CLEARANCE,
        /// The drum-side interface band.
        InterfaceBand => keep_out::INTERFACE_BAND,
        /// GUST's junction storey.
        Junction => keep_out::JUNCTION,
        /// The lift lobbies and core.
        LiftCore => keep_out::LIFT_CORE,
        /// The landings below.
        BelowHeads => keep_out::BELOW_HEADS,
        /// The walks' headroom.
        Walk => keep_out::WALK,
    }
}

named_enum! {
    /// One of the user's questions on the plan ([`question`]'s names).
    pub enum QuestionId {
        /// Q1, handedness.
        Handedness => question::HANDEDNESS,
        /// Q2, the stadium envelope.
        StadiumEnvelope => question::STADIUM_ENVELOPE,
        /// Q3, the drum-side interface.
        DrumInterface => question::DRUM_INTERFACE,
        /// Q4, the TERRACE stop.
        TerraceStop => question::TERRACE_STOP,
        /// Q5, SKY GATE's terraces.
        GateTerraces => question::GATE_TERRACES,
        /// Q6, drop-offs.
        DropOffs => question::DROP_OFFS,
        /// Q7, Below and the train.
        BelowTrain => question::BELOW_TRAIN,
        /// Q8, GUST's junction height.
        JunctionHeight => question::JUNCTION_HEIGHT,
        /// Q9, the ceiling painting's form.
        CeilingForm => question::CEILING_FORM,
        /// Q10, the part count.
        PartCount => question::PART_COUNT,
        /// Q11, the Sky Garden at floor 181.
        SkyGarden181 => question::SKY_GARDEN_181,
    }
}
