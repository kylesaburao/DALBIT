//! The compounds' names and detail under their Python names (`seoul_production.py`, `seoul_production_compounds.py`),
//! one home each; `tests/compounds_drift.rs` holds every literal to its Python text. Studs, except where a name says
//! metres.

use crate::frame::{CONCRETE, STEEL_LIGHT, STRUCTURAL, TECHNICAL, palette};

/// The archive roles the compounds read (`seoul_production.Role`).
pub mod role {
    /// `Role.PAD`.
    pub const PAD: &str = "independent_foundation";
    /// `Role.PLINTH`.
    pub const PLINTH: &str = "compound_plinth";
    /// `Role.FENCE`.
    pub const FENCE: &str = "fence_panel";
    /// `Role.COLUMN`.
    pub const COLUMN: &str = "pylon_column";
    /// `Role.HORIZONTAL`.
    pub const HORIZONTAL: &str = "pylon_horizontal";
    /// `Role.DIAGONAL`.
    pub const DIAGONAL: &str = "pylon_diagonal";
    /// `Role.CAP`.
    pub const CAP: &str = "pylon_cap";
    /// `Role.STILE`.
    pub const STILE: &str = "ladder_stile";
    /// `Role.RUNG`.
    pub const RUNG: &str = "ladder_rung";
    /// `Role.PLATFORM`.
    pub const PLATFORM: &str = "service_platform";
    /// `Role.GUARD`.
    pub const GUARD: &str = "safety_guard";
    /// `Role.TRAY`.
    pub const TRAY: &str = "vertical_cable_tray";
    /// `Role.ARRAY_HANGER`.
    pub const ARRAY_HANGER: &str = "array_hanger";
    /// `Role.ARRAY_SUSPENSION`.
    pub const ARRAY_SUSPENSION: &str = "array_suspension";
    /// `Role.LINE_ARRAY`.
    pub const LINE_ARRAY: &str = "line_array_module";
    /// `Role.PYLON_HEAD`.
    pub const PYLON_HEAD: &str = "moving_head";
    /// `Role.PYLON_LASER`.
    pub const PYLON_LASER: &str = "laser_projector";
    /// `Role.DISTRIBUTION`.
    pub const DISTRIBUTION: &str = "distribution_cabinet";
    /// `Role.NETWORK`.
    pub const NETWORK: &str = "network_cabinet";
    /// `Role.HAZE`.
    pub const HAZE: &str = "haze_cabinet";
    /// `Role.STAGE`.
    pub const STAGE: &str = "stage_base";
    /// `Role.SHAFT`.
    pub const SHAFT: &str = "production_shaft";
    /// `Role.CABLE_ROUTE`.
    pub const CABLE_ROUTE: &str = "buried_cable_route";

    /// `PRODUCTION_ROLES` (`seoul_production.py:110`): every compound member's role, in the Python's order.
    pub const PRODUCTION_ROLES: [&str; 20] = [
        PAD,
        PLINTH,
        FENCE,
        COLUMN,
        HORIZONTAL,
        DIAGONAL,
        CAP,
        STILE,
        RUNG,
        PLATFORM,
        GUARD,
        TRAY,
        ARRAY_HANGER,
        ARRAY_SUSPENSION,
        LINE_ARRAY,
        PYLON_HEAD,
        PYLON_LASER,
        DISTRIBUTION,
        NETWORK,
        HAZE,
    ];

    /// `CABINET_KIND`'s roles (`seoul_production.py:127`), in its order.
    pub const CABINETS: [&str; 3] = [DISTRIBUTION, NETWORK, HAZE];
}

/// The archive metadata keys read.
pub mod meta {
    /// A plinth's compound.
    pub const TOWER_INDEX: &str = "tower_index";
    /// A plinth's archive azimuth.
    pub const AZIMUTH: &str = "azimuth_deg";
    /// A line-array module's place in its array.
    pub const ARRAY_INDEX: &str = "array_index";
    /// A line-array module's aim.
    pub const OUTWARD_AZIMUTH: &str = "outward_azimuth_deg";
}

// `seoul_production.py`.
/// Studs each side between the gate leaf and its posts (`GATE_CLEARANCE`, `:195`).
pub const GATE_CLEARANCE: f64 = 0.1;
/// Metres: two fence panel ends this close share one post (`POST_TOL`, `:45`).
pub const POST_TOL: f64 = 1e-3;
/// A length a corner may pass a face and still fit (`FIT_TOL`, `:46`).
pub const FIT_TOL: f64 = 1e-3;
/// Metres: s5's L1 finished floor, every riser's foot (`L1_FLOOR_M`, `:240`).
pub const L1_FLOOR_M: f64 = -6.0;
/// The plan y studs compounds 3 and 4 move away from NEEDLE's drum-side fin (`COMPOUND_FIN_SHIFT`, `:203`).
pub const COMPOUND_FIN_SHIFT: f64 = 5.6;
/// `COMPOUND_SHIFT_Y` (`:204`): the plan y studs a compound moves by, by compound.
pub const COMPOUND_SHIFT_Y: [(u32, f64); 2] = [(3, -COMPOUND_FIN_SHIFT), (4, COMPOUND_FIN_SHIFT)];

/// The plan y a compound moves by (0 for an unmoved one).
#[must_use]
pub fn shift_y(compound: u32) -> f64 {
    COMPOUND_SHIFT_Y
        .iter()
        .find(|(n, _)| *n == compound)
        .map_or(0.0, |&(_, dy)| dy)
}

/// The Finish table's entries the compounds read beyond the frame's (`FINISH`, `seoul_production.py:174,179`):
/// `fence`, dark metal mesh.
pub const FENCE: &str = "Grate";
/// `bronze`: the house's warm metal.
pub const BRONZE: &str = "Brass";

/// An archive material's finish key (`FINISH` of the compounds' `MAT` keys).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mat {
    /// `concrete`.
    Concrete,
    /// `structural`.
    Structural,
    /// `steel_light`.
    Steel,
    /// `fence`.
    Fence,
    /// `technical`.
    Technical,
    /// `bronze`.
    Bronze,
}

impl Mat {
    /// Every material.
    pub const ALL: [Self; 6] = [
        Self::Concrete,
        Self::Structural,
        Self::Steel,
        Self::Fence,
        Self::Technical,
        Self::Bronze,
    ];

    /// The finish key.
    #[must_use]
    pub fn finish(self) -> String {
        palette(match self {
            Self::Concrete => CONCRETE,
            Self::Structural => STRUCTURAL,
            Self::Steel => STEEL_LIGHT,
            Self::Fence => FENCE,
            Self::Technical => TECHNICAL,
            Self::Bronze => BRONZE,
        })
    }
}

// `seoul_production_compounds.py`: the fence.
/// A post's square section (`FENCE_POST_W`, `:70`).
pub const FENCE_POST_W: f64 = 0.6;
/// The most a panel's posts stand apart (`FENCE_POST_PITCH`, `:71`).
pub const FENCE_POST_PITCH: f64 = 8.0;
/// A post's foot plate: side, thickness (`FENCE_FOOT`, `:72`).
pub const FENCE_FOOT: [f64; 2] = [1.0, 0.15];
/// A rail's depth (`FENCE_RAIL_H`, `:73`).
pub const FENCE_RAIL_H: f64 = 0.3;
/// The bottom rail's centre above the plinth top (`FENCE_RAIL_LIFT`, `:74`).
pub const FENCE_RAIL_LIFT: f64 = 0.5;
/// A mesh bar's square section (`FENCE_BAR_W`, `:75`).
pub const FENCE_BAR_W: f64 = 0.15;
/// Mesh bars' spacing (`FENCE_BAR_PITCH`, `:76`).
pub const FENCE_BAR_PITCH: f64 = 0.6;

// The gate.
/// Its Kit.Sound.Doors key (`GATE_SOUND`, `:79`).
pub const GATE_SOUND: &str = "Flush";
/// The leaf's bottom above the plinth top (`GATE_FOOT_CLEAR`, `:80`).
pub const GATE_FOOT_CLEAR: f64 = 0.3;
/// The leaf's frame members' width (`GATE_STILE_W`, `:81`).
pub const GATE_STILE_W: f64 = 0.4;
/// A hinge knuckle: diameter, height (`GATE_KNUCKLE`, `:82`).
pub const GATE_KNUCKLE: [f64; 2] = [0.35, 0.6];
/// The knuckles' heights as shares of the leaf (`GATE_KNUCKLE_AT`, `:83`).
pub const GATE_KNUCKLE_AT: [f64; 2] = [0.15, 0.85];
/// The latch box: along, across, up (`GATE_LATCH`, `:84`).
pub const GATE_LATCH: [f64; 3] = [0.3, 0.5, 0.6];

// The ground.
/// The brass line on the plinth's top edges: width, height (`PLINTH_BRASS`, `:87`).
pub const PLINTH_BRASS: [f64; 2] = [0.12, 0.06];
/// Round the hatch plate inside its opening (`HATCH_GAP`, `:88`).
pub const HATCH_GAP: f64 = 0.1;
/// The hatch plate's thickness (`HATCH_T`, `:89`).
pub const HATCH_T: f64 = 0.2;
/// A hatch hinge knuckle: diameter, length (`HATCH_KNUCKLE`, `:90`).
pub const HATCH_KNUCKLE: [f64; 2] = [0.3, 0.8];
/// The knuckles' places as shares along the hinge edge (`HATCH_KNUCKLE_AT`, `:91`).
pub const HATCH_KNUCKLE_AT: [f64; 2] = [0.25, 0.75];
/// The lift handle: along, proud, tall (`HATCH_HANDLE`, `:92`).
pub const HATCH_HANDLE: [f64; 3] = [0.8, 0.1, 0.15];
/// The handle's centre below the propped plate's top edge (`HATCH_HANDLE_DROP`, `:93`).
pub const HATCH_HANDLE_DROP: f64 = 0.4;

// The cabinets.
/// The Kind whose top stays clear (`CABINET_HAZE`, `:96`).
pub const CABINET_HAZE: &str = "Haze";
/// The base: height, reveal past the body each side (`CAB_BASE`, `:97`).
pub const CAB_BASE: [f64; 2] = [0.5, 0.1];
/// A door seam: width, proud (`CAB_SEAM`, `:98`).
pub const CAB_SEAM: [f64; 2] = [0.06, 0.03];
/// The doors' top seam as a share of the body's height (`CAB_HEADER_AT`, `:99`).
pub const CAB_HEADER_AT: f64 = 0.8;
/// A door handle: across, proud, tall (`CAB_HANDLE`, `:100`).
pub const CAB_HANDLE: [f64; 3] = [0.12, 0.1, 0.6];
/// A handle's distance from the centre seam (`CAB_HANDLE_OFF`, `:101`).
pub const CAB_HANDLE_OFF: f64 = 0.3;
/// Side vents: slats (`CAB_VENT[0]`, `:102`).
pub const CAB_VENT_SLATS: u32 = 4;
/// Side vents: slat height, pitch, the top slat's drop below the body's top (`CAB_VENT[1:]`, `:102`).
pub const CAB_VENT: [f64; 3] = [0.12, 0.3, 0.6];
/// A slat's length as a share of the cabinet's depth (`CAB_VENT_SHARE`, `:103`).
pub const CAB_VENT_SHARE: f64 = 0.6;
/// The drip cap: overhang each side, thickness (`CAB_ROOF`, `:104`).
pub const CAB_ROOF: [f64; 2] = [0.15, 0.12];

// The pylon.
/// A column's base plate: side as a multiple of the column's width, thickness (`BASE_PLATE`, `:107`).
pub const BASE_PLATE: [f64; 2] = [2.0, 0.2];
/// An anchor bolt: diameter, height, inset from the plate's edge (`BOLT`, `:108`).
pub const BOLT: [f64; 3] = [0.18, 0.2, 0.25];
/// A column collar: proud each side, height (`COLLAR`, `:109`).
pub const COLLAR: [f64; 2] = [0.1, 0.5];
/// The brass line on the cap's top edges: width, height (`CAP_BRASS`, `:110`).
pub const CAP_BRASS: [f64; 2] = [0.15, 0.08];
/// A cable tray clamp: proud each side, height, the most apart (`TRAY_CLAMP`, `:111`).
pub const TRAY_CLAMP: [f64; 3] = [0.08, 0.25, 6.0];
/// The shackle ball where the suspension meets the hanger (`SHACKLE_D`, `:112`).
pub const SHACKLE_D: f64 = 0.5;
/// Landing grating bars: width, pitch, proud (`GRATING`, `:113`).
pub const GRATING: [f64; 3] = [0.1, 0.5, 0.04];
/// A landing kick plate: thickness, height (`KICK`, `:114`).
pub const KICK: [f64; 2] = [0.1, 0.5];
/// A guard post: square section, the most apart (`GUARD_POST`, `:115`).
pub const GUARD_POST: [f64; 2] = [0.25, 4.0];
/// The guard's mid rail as a share of the top rail's height above the deck (`GUARD_MID_AT`, `:116`).
pub const GUARD_MID_AT: f64 = 0.5;
/// The default rung diameter (`LADDER_RUNG_D`, `:117`).
pub const LADDER_RUNG_D: f64 = 0.27;

// The climbing line.
/// An opening's clearance past each stile's outer face, the ladder's back and the climber (`LADDER_CLEAR`, `:121`).
pub const LADDER_CLEAR: f64 = 0.1;
/// The climbing line's depth as a share of a standing avatar (`CLIMB_ROOM_SHARE`, `:122`).
pub const CLIMB_ROOM_SHARE: f64 = 0.5;
/// The stiles' reach above the top surface as a share of a standing avatar (`LADDER_HANDHOLD_SHARE`, `:125`).
pub const LADDER_HANDHOLD_SHARE: f64 = 0.65;

// The riser well.
/// The riser box's own u wall that is the way in (`ACCESS_SIDE`, `:130`).
pub const ACCESS_SIDE: f64 = -1.0;
/// Touching guard bars' pitch (`TOUCHING_BAR_PITCH`, `:136`): the fence's bar width.
pub const TOUCHING_BAR_PITCH: f64 = FENCE_BAR_W;

// Rows.
/// The most parts in one model (`CHUNK_LIMIT`, `:140`).
pub const CHUNK_LIMIT: usize = 1000;
/// The detail rules' tolerance (`EPS`, `:150`).
pub const EPS: f64 = 1e-6;
/// A fence panel's ends this close across a well side run along it (`ALIGN_TOL`, `:151`).
pub const ALIGN_TOL: f64 = 1e-2;
/// A quarter turn, degrees (`QUARTER`, `:153`).
pub const QUARTER: f64 = 90.0;

/// A detail part's component suffix (`D`, `:160`): `<role>.<detail>`.
pub mod part {
    /// `D["piece"]`.
    pub const PIECE: &str = "piece";
    /// `D["brass"]`.
    pub const BRASS: &str = "brass";
    /// `D["knuckle"]`.
    pub const KNUCKLE: &str = "knuckle";
    /// `D["handle"]`.
    pub const HANDLE: &str = "handle";
    /// `D["post"]`.
    pub const POST: &str = "post";
    /// `D["foot"]`.
    pub const FOOT: &str = "foot";
    /// `D["rail"]`.
    pub const RAIL: &str = "rail";
    /// `D["bar"]`.
    pub const BAR: &str = "bar";
    /// `D["stile"]`.
    pub const STILE: &str = "stile";
    /// `D["latch"]`.
    pub const LATCH: &str = "latch";
    /// `D["base"]`.
    pub const BASE: &str = "base";
    /// `D["seam"]`.
    pub const SEAM: &str = "seam";
    /// `D["vent"]`.
    pub const VENT: &str = "vent";
    /// `D["roof"]`.
    pub const ROOF: &str = "roof";
    /// `D["plate"]`.
    pub const PLATE: &str = "plate";
    /// `D["bolt"]`.
    pub const BOLT: &str = "bolt";
    /// `D["collar"]`.
    pub const COLLAR: &str = "collar";
    /// `D["clamp"]`.
    pub const CLAMP: &str = "clamp";
    /// `D["shackle"]`.
    pub const SHACKLE: &str = "shackle";
    /// `D["grating"]`.
    pub const GRATING: &str = "grating";
    /// `D["kick"]`.
    pub const KICK: &str = "kick";
    /// `DETAIL_SEP` (`:149`).
    pub const SEP: &str = ".";
}

/// The compound's sub-models (`SUB`, `:142`, one home in `names::rows::model::COMPOUND_SUBS`), named here in the order
/// `_one` makes them (`:938-943`): the gate's leaf model last.
pub mod sub {
    use crate::names::rows::model::COMPOUND_SUBS;

    /// `SUB["Ground"]`.
    pub const GROUND: &str = COMPOUND_SUBS[0];
    /// `SUB["Fence"]`.
    pub const FENCE: &str = COMPOUND_SUBS[1];
    /// `SUB["Gate"]`.
    pub const GATE: &str = COMPOUND_SUBS[2];
    /// `SUB["Cabinets"]`.
    pub const CABINETS: &str = COMPOUND_SUBS[3];
    /// `SUB["Pylon"]`.
    pub const PYLON: &str = COMPOUND_SUBS[4];
    /// `SUB["Ladder"]`.
    pub const LADDER: &str = COMPOUND_SUBS[5];
}
