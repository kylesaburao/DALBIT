//! The Stadium's row names as the Python writes them: the Meta groups, the sourceId patterns and the model names,
//! with the functions that fill a pattern's fields the way its `%` format does. The Meta components are
//! [`crate::names::components`]'; the door leaves' names [`crate::names::doors`]'. The wall line runs' models and strip
//! component are `seoul_core::consts::wall_lines`'; a kit chunk model's name (`JointBlock<T>_<n>`) is
//! `seoul_core::rows::house::chunk_name`.

/// The Meta groups.
pub mod group {
    /// The drum's, wall's, entrances' and forks' (`GROUP`, `seoul_stadium_drum.py:95`): the show runs'
    /// `STADIUM_GROUP`, its one home.
    pub const STADIUM: &str = seoul_core::consts::show_runs::STADIUM_GROUP;
    /// The floor's (`GROUP`, `seoul_stadium_floor.py:137`).
    pub const SITE: &str = "site";
    /// The stage's (`GROUP`, `seoul_stadium_stage.py:57`).
    pub const STAGE: &str = "stage";
}

/// sourceIds and the house ids' role segments. A house id is `seoul_core::rows::house::house_id(group, role, n)`
/// (`HOUSE_ID`, `house.<group>.<role>.%03d`, `seoul_stadium_drum.py:100` and `seoul_stadium_floor.py:140`).
pub mod source {
    /// `H_BASE` (`seoul_stadium_drum.py:101`).
    pub const BASE: &str = "base";
    /// `H_BASE_CORE` (`:101`).
    pub const BASE_CORE: &str = "base_core";
    /// `H_FOOT` (`:101`).
    pub const FOOT_BAND: &str = "foot_band";
    /// `H_ROOF` (`:102`).
    pub const CONCOURSE_ROOF: &str = "concourse_roof";
    /// `H_SCREEN` (`:102`).
    pub const END_SCREEN: &str = "end_screen";
    /// `H_PIER` (`seoul_stadium_wall.py:75`).
    pub const OUTER_PIER: &str = "outer_pier";
    /// `H_RING` (`:75`).
    pub const RING_BEAM: &str = "ring_beam";
    /// `H_JOINT` (`:75`).
    pub const JOINT_BEAM: &str = "joint_beam";
    /// `H_ARCH` (`:75`).
    pub const ARCH_BEAM: &str = "arch_beam";
    /// `H_LOUVRE` (`:75`).
    pub const LOUVRE: &str = "louvre";
    /// `H_FORK_SADDLE` (`:76`).
    pub const FORK_SADDLE: &str = "fork_saddle";
    /// `INNER_WALL_ID`'s role (`seoul_stadium_innerwall.py:88`).
    pub const INNER_GLAZING: &str = "inner_glazing";
    /// `INNER_PIER_ID`'s role (`seoul_stadium_innerwall_piers.py:74`).
    pub const INNER_PIER: &str = "inner_pier";
    /// `JOINT_PORTAL_ID`'s role (`seoul_stadium_entrances.py:92`).
    pub const JOINT_PORTAL: &str = "joint_portal";
    /// `ARRIVAL_JAMB_ID`'s role (`:90`; not built).
    pub const PORTAL_JAMB: &str = "portal_jamb";
    /// `TOTEM_ID`'s role (`:96`).
    pub const WAYFINDING_TOTEM: &str = "wayfinding_totem";
    /// `FORK_ID`'s role (`seoul_stadium_wall_forks.py:140`).
    pub const FORK: &str = "fork";
    /// `NODE_ID`'s role (`:141`).
    pub const FORK_NODE: &str = "fork_node";
    /// `SHOE_ID`'s role (`:142`).
    pub const FORK_SHOE: &str = "fork_shoe";
    /// `TIE_ID`'s role (`:143`).
    pub const FORK_TIE: &str = "fork_tie";
    /// `ARRIVAL_CANOPY_ID` (`seoul_stadium_entrances.py:94`).
    pub const ARRIVAL_CANOPY_ID: &str = "house.stadium.arrival_canopy.001";
    /// `LOBBY_PANEL_ID` (`:95`).
    pub const LOBBY_PANEL_ID: &str = "house.stadium.lobby_ceiling.001";
    /// `BACKING_ID` (`seoul_stadium_lobby.py:72`).
    pub const LOBBY_BACKING_ID: &str = "house.stadium.lobby_ceiling_backing.001";
    /// `SLAT_ID` (`seoul_stadium_lobby.py:73`).
    pub const LOBBY_SLAT_ID: &str = "house.stadium.lobby_ceiling_slat.001";
    /// `TRIM_ID` (`seoul_stadium_stage.py:62`).
    pub const DECK_TRIM_ID: &str = "house.stage.deck_trim.002";
    /// `GUARD_ID` (`seoul_stadium_stage.py:63`).
    pub const STAIR_GUARD_ID: &str = "house.stage.stair_guard.001";
    /// The floor's archive slabs (`GRADE_SLAB`, `CONCOURSE_SLAB`, `CHANNEL`, `seoul_stadium_floor.py:138`).
    pub const FLOOR_ARCHIVE: [&str; 3] = [
        "site.grade_slab.001",
        "site.concourse_slab.001",
        "site.drainage_channel.001",
    ];
}

/// Model names.
pub mod model {
    /// `MODEL_DRUM` (`Drum%02d`, `seoul_stadium_drum.py:111`).
    pub const DRUM: &str = "Drum";
    /// `MODEL_CONCOURSE` (`Concourse%02d`, `:112`).
    pub const CONCOURSE: &str = "Concourse";
    /// `MODEL_NAME` (`Floor%02d`, `seoul_stadium_floor.py:149`).
    pub const FLOOR: &str = "Floor";
    /// `MODEL_INNER_WALL` (`InnerWall%02d`, `seoul_stadium_innerwall.py:89`).
    pub const INNER_WALL: &str = "InnerWall";
    /// `MODEL_WALL` (`Wall%02d`, `seoul_stadium_wall.py:82`).
    pub const WALL: &str = "Wall";
    /// `MODEL_STAGE` (`seoul_stadium_stage.py:67`).
    pub const STAGE: &str = "Stage";
    /// `MODEL_SET` (`Set%02d`, `:68`).
    pub const SET: &str = "Set";
    /// `MODEL_REVEAL` (`Reveal%02d`, `:69`).
    pub const REVEAL: &str = "Reveal";
    /// `TASK_LIGHT` (`TaskLight%02d`, `:71`).
    pub const TASK_LIGHT: &str = "TaskLight";
    /// `BLOCK_MODEL`'s start (`JointBlock%s`, `seoul_stadium_wall_joints.py:48`), its tower's key after it.
    pub const JOINT_BLOCK: &str = "JointBlock";
    /// `FAMILY.STRUCTURE`'s start after the model prefix (`WallForks%s%02d`, `seoul_stadium_wall_forks.py:134`).
    pub const WALL_FORKS: &str = "WallForks";
    /// `FAMILY.LINE`'s start (`WallForkLine%s%s`, `:134`): its mouth's key, then `Ccw` or `Cw`.
    pub const WALL_FORK_LINE: &str = "WallForkLine";

    /// A numbered model name, `<base><n:02>` (`Drum%02d` and its siblings).
    #[must_use]
    pub fn numbered(base: &str, n: u32) -> String {
        format!("{base}{n:02}")
    }

    /// A tower's joint block model, `JointBlock<T>`.
    #[must_use]
    pub fn joint_block(tower: &str) -> String {
        format!("{JOINT_BLOCK}{tower}")
    }

    /// A mouth's fork structure model, `WallForks<AB><n:02>`.
    #[must_use]
    pub fn wall_forks(mouth: &str, n: u32) -> String {
        format!("{WALL_FORKS}{mouth}{n:02}")
    }

    /// A mouth's fork line model, `WallForkLine<AB><Ccw|Cw>`.
    #[must_use]
    pub fn wall_fork_line(mouth: &str, side: &str) -> String {
        format!("{WALL_FORK_LINE}{mouth}{side}")
    }
}
