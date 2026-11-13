//! The Towers checks' ids and keep-out classes (the plan's section 9), the game objects that replace study pieces
//! (section 6) and the user's questions on the plan (section 13b). [`crate::lower`]'s enums name their values from
//! here.

/// The Towers check ids (rows of `tools/rs/checks/tables/seoul.tiers`, b4's table).
pub mod check {
    /// No tower row more than `COPLANAR_SET` into the drum, the roof or the rig clearance.
    pub const CLEAR_STADIUM_ENVELOPE: &str = "towers.clear-stadium-envelope";
    /// Every study piece is mapped (lowered, replaced, cut or a listed conflict).
    pub const STUDY_MAP: &str = "towers.study-map";
    /// The interface band's rows equal the Python rows of those classes.
    pub const INTERFACE_PARITY: &str = "towers.interface-parity";
    /// No point of GUST's junction storey's footprint is open to the sky.
    pub const JUNCTION_ROOFED: &str = "towers.junction-roofed";
    /// Every `Lifts` path resolves to a LiftLobby in the pages.
    pub const LIFT_PATHS: &str = "towers.lift-paths";
    /// The walks are continuous.
    pub const WALKS: &str = "towers.walks";
    /// Every reachable edge over a drop has a guard.
    pub const GUARDS: &str = "towers.guards";
    /// No two parts' faces coplanar and overlapping.
    pub const COPLANAR: &str = "towers.coplanar";
    /// No ground-level row enters a study solid.
    pub const GROUND_INTRUSION: &str = "towers.ground-intrusion";
    /// The passage's floor is continuous from the drum seam to the hall's floor.
    pub const JOINT_FLOOR: &str = "towers.joint-floor";
    /// A primary-width walk from each Stadium exit through its tower door to the lift hall's mouth.
    pub const ROUTE_EXIT_HALL: &str = "towers.route-exit-hall";
    /// A primary-width walk from each street entrance into the hall to the lift hall's mouth.
    pub const ROUTE_STREET_HALL: &str = "towers.route-street-hall";
    /// Each service lift door has its two LiftDoor leaves and its LiftSeam.
    pub const SERVICE_DOORS: &str = "towers.service-doors";
    /// Every lift bank's lowest stop has a pit floor under its cars.
    pub const SHAFT_FLOORS: &str = "towers.shaft-floors";
    /// The place's part cap (an existing check, run with the new count).
    pub const PLACE_PART_CAP: &str = "core.place_part_cap";
}

/// The keep-out classes, reserved before any tower element.
pub mod keep_out {
    /// The stadium drum's outer line, street to the roof's top skin.
    pub const STADIUM_DRUM_WALL: &str = "stadium-drum-wall";
    /// The Roof's skin, read as peers from its committed page.
    pub const STADIUM_ROOF_SKIN: &str = "stadium-roof-skin";
    /// Production's rig envelopes, rings and fixtures with their clearances.
    pub const STADIUM_RIG_CLEARANCE: &str = "stadium-rig-clearance";
    /// The drum-side interface band's rows (passage, joint block, seat stone, shoes' stone, pilasters).
    pub const INTERFACE_BAND: &str = "interface-band";
    /// GUST's junction storey and its roof.
    pub const JUNCTION: &str = "junction";
    /// Each lift stop's lobby and the core in the hall.
    pub const LIFT_CORE: &str = "lift-core";
    /// The lobby stair's and the service lift's landings below.
    pub const BELOW_HEADS: &str = "below-heads";
    /// Headroom over the colonnade, the park's paths, the terraces' decks and the forecourts.
    pub const WALK: &str = "walk";
}

/// The game objects that replace study pieces (model names).
pub mod game_object {
    /// A tree (trunk, limbs and canopy balls) for a study `tree()` blob.
    pub const TREE: &str = "Tree";
    /// One of the Sky Garden's plants or rocks, built as the Sky Garden builds it, for a park blob.
    pub const SKY_GARDEN_PLANT: &str = "SkyGardenPlant";
    /// An umbrella for a park canopy blob.
    pub const UMBRELLA: &str = "Umbrella";
    /// A seal with the tower's name in seal Hangul, for the study's white grid.
    pub const SEAL: &str = "Seal";
    /// SKY GATE park's core shell with today's `LiftLobby` inside, for the study's core block.
    pub const CORE_SHELL: &str = "CoreShell";
    /// The ground level's plinth band (G3, `game::ground`), for the study's plinth prisms.
    pub const PLINTH_BAND: &str = "PlinthBand";
    /// A tower door's leaves and pulls standing open (`game::ground::joint`), for the junction seat's closed leaves.
    pub const DOOR_LEAVES: &str = "DoorLeaves";
    /// SKY GATE park's pine trunk, leaning in segments as the Sky Garden's, for the study's upright trunk box.
    pub const PINE_TRUNK: &str = "PineTrunk";
    /// SKY GATE park's bamboo culm, leaning as the Sky Garden's, for the study's upright culm box.
    pub const CULM: &str = "Culm";
    /// SKY GATE park's stepping stone, turned to its route, for the study's stone box.
    pub const STEPPING_STONE: &str = "SteppingStone";
    /// SKY GATE park's jeongja with round posts and a tiled roof, for the study's posts, roof and finial.
    pub const JEONGJA: &str = "Jeongja";
    /// The junction storey's glazing under MOONLIGHT's move (`game::junction`), for GUST's warm junction prism.
    pub const JUNCTION_GLAZING: &str = "JunctionGlazing";
}

/// The user's questions on the plan (section 13b), by number.
pub mod question {
    /// Q1: the study's frame read as Roblox's (handedness).
    pub const HANDEDNESS: &str = "Q1";
    /// Q2: study pieces that enter the stadium's envelope.
    pub const STADIUM_ENVELOPE: &str = "Q2";
    /// Q3: the drum-side interface.
    pub const DRUM_INTERFACE: &str = "Q3";
    /// Q4: the TERRACE stop.
    pub const TERRACE_STOP: &str = "Q4";
    /// Q5: SKY GATE's six terraces.
    pub const GATE_TERRACES: &str = "Q5";
    /// Q6: drop-offs.
    pub const DROP_OFFS: &str = "Q6";
    /// Q7: "Below and the train".
    pub const BELOW_TRAIN: &str = "Q7";
    /// Q8: GUST's junction height.
    pub const JUNCTION_HEIGHT: &str = "Q8";
    /// Q9: the ceiling painting's form.
    pub const CEILING_FORM: &str = "Q9";
    /// Q10: the part count.
    pub const PART_COUNT: &str = "Q10";
    /// Q11: the Sky Garden at floor 181.
    pub const SKY_GARDEN_181: &str = "Q11";
}
