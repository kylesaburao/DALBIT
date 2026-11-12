//! The Stadium's Meta components as the Python writes them, one module per builder; each cites its constant.

/// The drum's (`seoul_stadium_drum.py:105-108`).
pub mod drum {
    /// `C_COLUMN` (`ROLE_COLUMN`, `:97`).
    pub const COLUMN: &str = "perimeter_column";
    /// `C_BASE`.
    pub const BASE: &str = "base";
    /// `C_BASE_CORE`.
    pub const BASE_CORE: &str = "base_core";
    /// `C_PLINTH`.
    pub const PLINTH: &str = "plinth";
    /// `C_FOOT_GLOW`.
    pub const FOOT_GLOW: &str = "foot_glow";
    /// `C_FOOT_LIP`.
    pub const FOOT_LIP: &str = "foot_lip";
    /// `C_ROOF`.
    pub const ROOF_SLAB: &str = "roof_slab";
    /// `C_SOFFIT`.
    pub const SOFFIT: &str = "soffit";
    /// `C_COVE`.
    pub const COVE: &str = "cove";
    /// `C_BRASS`.
    pub const BRASS_LINE: &str = "brass_line";
    /// `C_SCREEN`.
    pub const END_SCREEN: &str = "end_screen";
}

/// The outer wall's (`seoul_stadium_wall.py:77-81`).
pub mod wall {
    /// `C_PIER`.
    pub const PIER_OAK: &str = "pier_oak";
    /// `C_PIER_CORE`.
    pub const PIER_CORE: &str = "pier_core";
    /// `C_PIER_BAND`.
    pub const PIER_BAND: &str = "pier_band";
    /// `C_SHOE`.
    pub const PIER_SHOE: &str = "pier_shoe";
    /// `C_BOLT`.
    pub const BOLT_CAP: &str = "bolt_cap";
    /// `C_SADDLE`.
    pub const PIER_SADDLE: &str = "pier_saddle";
    /// `C_TIE`.
    pub const PIER_TIE: &str = "pier_tie";
    /// `C_FORK_SADDLE`.
    pub const FORK_SADDLE: &str = "fork_saddle";
    /// `C_PIER_BASE`.
    pub const PIER_BASE: &str = "pier_base";
    /// `C_PIER_BASE_CORE`.
    pub const PIER_BASE_CORE: &str = "pier_base_core";
    /// `C_BEAM`.
    pub const BEAM_OAK: &str = "beam_oak";
    /// `C_CORE`.
    pub const BEAM_CORE: &str = "beam_core";
    /// `C_SHINGLE`.
    pub const SHINGLE: &str = "shingle";
    /// `C_RAISED`.
    pub const RAISED_TILE: &str = "raised_tile";
    /// `C_LOUVRE`.
    pub const LOUVRE: &str = "louvre";
    /// `ROLE`: the joint block's Meta role and component (`seoul_stadium_joint_block.py:87`).
    pub const JOINT_BLOCK: &str = "joint_block";
}

/// The floor's roles, its house ids' role segment and its rows' component (`seoul_stadium_floor.py:141-145`).
pub mod floor {
    /// `ROLE_GRADE`.
    pub const GRADE_SLAB: &str = "grade_slab";
    /// `ROLE_CONCOURSE`.
    pub const CONCOURSE_SLAB: &str = "concourse_slab";
    /// `ROLE_CHANNEL`.
    pub const DRAINAGE_CHANNEL: &str = "drainage_channel";
    /// `ROLE_EDGE`.
    pub const EDGE_LINE: &str = "edge_line";
    /// `ROLE_BAND`.
    pub const FLOOR_BAND: &str = "floor_band";
    /// `ROLE_JOINT`.
    pub const FLOOR_JOINT: &str = "floor_joint";
    /// `ROLE_LINE`.
    pub const BRASS_LINE: &str = "brass_line";
    /// `ROLE_SLOT`.
    pub const DRAIN_SLOT: &str = "drain_slot";
    /// `ROLE_RUNNER`.
    pub const RUNNER: &str = "runner";
    /// `ROLE_RUNNER_EDGE`.
    pub const RUNNER_EDGE: &str = "runner_edge";
    /// `ROLE_NOSING`.
    pub const WELL_NOSING: &str = "well_nosing";
    /// `ROLE_GUARD`.
    pub const WELL_GUARD: &str = "well_guard";
    /// `ROLE_SIGN`.
    pub const STAIR_SIGN: &str = "stair_sign";
    /// `ROLE_TRIM`.
    pub const RISER_TRIM: &str = "riser_trim";
}

/// The stage's (`seoul_stadium_stage.py:82-89`).
pub mod stage {
    /// `C_INNER_LEAF`.
    pub const INNER_LEAF: &str = "inner_leaf";
    /// `C_WALL`.
    pub const OUTER_LEAF: &str = "outer_leaf";
    /// `C_JOINT`.
    pub const JOINT: &str = "joint";
    /// `C_DECK`.
    pub const DECK: &str = "deck";
    /// `C_TRIM`.
    pub const TRIM: &str = "trim";
    /// `C_SHOE`.
    pub const GUARD_SHOE: &str = "guard_shoe";
    /// `C_GLASS`.
    pub const GUARD_GLASS: &str = "guard_glass";
    /// `C_RAIL`.
    pub const GUARD_RAIL: &str = "guard_rail";
    /// `C_PARAPET`.
    pub const OUTER_LEAF_UPPER: &str = "outer_leaf_upper";
    /// `C_CAP`.
    pub const CAP_LINE: &str = "cap_line";
}

/// The DJ sets' (`seoul_stadium_djgear.py:65-79`).
pub mod djgear {
    /// `C_REVEAL`.
    pub const REVEAL: &str = "reveal";
    /// `C_TOP`.
    pub const TOP: &str = "top";
    /// `C_EDGE`.
    pub const EDGE: &str = "edge";
    /// `C_CABINET`.
    pub const CABINET: &str = "cabinet";
    /// `C_CAB_KICK`.
    pub const CABINET_KICK: &str = "cabinet_kick";
    /// `C_TASK`.
    pub const TASK_LIGHT: &str = "task_light";
    /// `C_MIXER`.
    pub const MIXER: &str = "mixer";
    /// `C_MIX_STRIP`.
    pub const MIXER_STRIP: &str = "mixer_strip";
    /// `C_CHANNEL_FADER`.
    pub const CHANNEL_FADER: &str = "channel_fader";
    /// `C_KNOB`.
    pub const KNOB: &str = "knob";
    /// `C_MIX_CUE`.
    pub const MIX_CUE: &str = "mix_cue";
    /// `C_METER`.
    pub const LEVEL_METER: &str = "level_meter";
    /// `C_PLAYER`.
    pub const PLAYER: &str = "player";
    /// `C_JOG`.
    pub const JOG: &str = "jog";
    /// `C_JOG_HUB`.
    pub const JOG_HUB: &str = "jog_hub";
    /// `C_PLAYER_SCREEN`.
    pub const PLAYER_SCREEN: &str = "player_screen";
    /// `C_BUTTON`.
    pub const BUTTON: &str = "button";
    /// `C_PITCH`.
    pub const PITCH_FADER: &str = "pitch_fader";
    /// `C_GROMMET`.
    pub const GROMMET: &str = "grommet";
    /// `C_STAND_LEG`.
    pub const STAND_LEG: &str = "stand_leg";
    /// `C_STAND_TOP`.
    pub const STAND_TOP: &str = "stand_top";
    /// `C_LAPTOP`.
    pub const LAPTOP: &str = "laptop";
    /// `C_LAPTOP_KEYS`.
    pub const KEYS: &str = "keys";
    /// `C_LAPTOP_PAD`.
    pub const TRACKPAD: &str = "trackpad";
    /// `C_LAPTOP_LID`.
    pub const LAPTOP_LID: &str = "laptop_lid";
    /// `C_LAPTOP_SCREEN`.
    pub const LAPTOP_SCREEN: &str = "laptop_screen";
    /// `C_CUSHION`.
    pub const EAR_CUSHION: &str = "ear_cushion";
    /// `C_EAR_CUP`.
    pub const EAR_CUP: &str = "ear_cup";
    /// `C_CUP_RING`.
    pub const CUP_RING: &str = "cup_ring";
    /// `C_BAND`.
    pub const HEADBAND: &str = "headband";
}

/// The forks' (`FAMILY`'s components, `seoul_stadium_wall_forks.py:134-137`; `FAMILY.TOP_SHOE` is
/// `seoul_core::consts::forks::FAMILY.top_shoe`).
pub mod forks {
    /// `BRANCH`.
    pub const BRANCH: &str = "fork_branch";
    /// `FILL`.
    pub const FILL: &str = "fork_fill";
    /// `NODE_PLATE`.
    pub const NODE_PLATE: &str = "fork_node_plate";
    /// `PACKED_PLATE`.
    pub const PACKED_PLATE: &str = "fork_packed_plate";
    /// `BOLT`.
    pub const BOLT: &str = "fork_bolt";
    /// `TENON`.
    pub const TENON: &str = "fork_tenon";
    /// `SOCKET`.
    pub const SOCKET: &str = "fork_socket";
    /// `SOCKET_CHEEK`.
    pub const SOCKET_CHEEK: &str = "fork_socket_cheek";
    /// `KNUCKLE`.
    pub const KNUCKLE: &str = "fork_knuckle";
    /// `BASE`.
    pub const BASE: &str = "fork_base";
    /// `UPLIGHT`.
    pub const UPLIGHT: &str = "fork_uplight";
    /// `LINE_STRIP`.
    pub const LINE_STRIP: &str = "fork_line";
    /// `TIE`.
    pub const TIE: &str = "fork_tie";
    /// `TIE_FILL`.
    pub const TIE_FILL: &str = "fork_tie_fill";
    /// `TIE_SHOE`.
    pub const TIE_SHOE: &str = "fork_tie_shoe";
    /// `TIE_SEAT`.
    pub const TIE_SEAT: &str = "fork_tie_seat";
}
