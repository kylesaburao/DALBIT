//! The Stadium's crate-local keep-out classes (`docs/detail-notes/62/rust-production-stadium.md` section 4), one table
//! of `seoul_core::keepouts::KeepOutRow`s: each class, the node kinds that reserve it, the named clearance its solid
//! is grown by (a pointer to the value's one home) and the kinds that must clear it. The classes read across sections
//! (`stadium-drum-wall`, `joint-block`, `fork` and the rest) are `seoul_core::keepouts`'.

use keepout::KeepOutClass;
use seoul_core::consts::forks::FORKS_PY;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::keepouts::{CONTACT, ClearanceSource, KeepOutRow};

use crate::error::StadiumError;
use crate::names::kinds::*;

// The class names.

/// The floors' openings: risers, wells, arrival, deck pieces, lobby and seam cuts.
pub const OPENING: &str = "opening";
/// Each opening's strip or joint wedge, to the span head.
pub const OPENING_SPAN: &str = "opening-span";
/// A well head: the well's rectangle grown by `head_reach`.
pub const WELL_HEAD_CLASS: &str = "well-head";
/// The walking lane round a well head.
pub const WELL_LANE: &str = "well-lane";
/// The stage deck's stair opening, grown by the trim.
pub const DECK_OPENING: &str = "deck-opening";
/// The stair's guard.
pub const STAIR_GUARD: &str = "stair-guard";
/// The arrival's lobby ceiling panel.
pub const LOBBY_PANEL: &str = "lobby-panel";
/// A joint's arc pieces and walk band.
pub const JOINT_LANE: &str = "joint-lane";
/// The outer piers (the grid's strips and the built solids).
pub const WALL_PIER_CLASS: &str = "wall-pier";
/// The ring beam with its cap.
pub const WALL_RING_CAP: &str = "wall-ring-cap";
/// The wall's members: joint beams, arch beam, fork saddles.
pub const WALL_STRUCTURE: &str = "wall-structure";
/// The louvres' blades and edge strips.
pub const LOUVRE: &str = "louvre";
/// The forks' light housings and strips.
pub const FORK_LIGHT: &str = "fork-light";

/// The floor's module.
pub const FLOOR_PY: &str = "studio/context/seoul_stadium_floor.py";
/// The stage's module.
pub const STAGE_PY: &str = "studio/context/seoul_stadium_stage.py";
/// The lobby's Kit table and its reveal (`LIFT_HALL`, `KIT_REVEAL`, `seoul_stadium_lobby.py:69-70`).
pub const LOBBY_REVEAL_PATH: [&str; 2] = ["LiftHall", "REVEAL"];
/// `stair-guard`'s clearance name: the sum `ctx.studs(TRIM_W + SHOE_D)` the stage's lane checks pass
/// (`seoul_stadium_stage.py:727`; the Python names no constant for it).
pub const TRIM_W_PLUS_SHOE_D: &str = "TRIM_W_PLUS_SHOE_D";

const COPLANAR_SET: &[&str] = &COPLANAR_SET_PATH;
/// The table, one row per class.
pub const KEEP_OUT: [KeepOutRow; 13] = [
    KeepOutRow {
        class: OPENING,
        reserved_by: &[OPENINGS],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[
            FLOOR_AUDIENCE,
            FLOOR_RING,
            FLOOR_RUNNER,
            FLOOR_INLAY,
            DRUM_BAY,
            INNERWALL,
        ],
    },
    KeepOutRow {
        class: OPENING_SPAN,
        reserved_by: &[SPANS],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[
            WALL_RING,
            WALL_PIER,
            WALL_JOINT_BEAM,
            WALL_ARCH,
            WALL_FORK_SADDLE,
            WALL_LOUVRE,
            WALL_BAND,
            WALL_PANE,
            DRUM_BAY,
            END_SCREEN,
            COLUMN,
            WALL_BASE,
            WALL_BASE_CORE,
            ENTRANCE,
        ],
    },
    KeepOutRow {
        class: WELL_HEAD_CLASS,
        reserved_by: &[WELL_HEAD],
        clearance: "head_reach",
        source: ClearanceSource::Datum {
            file: FLOOR_PY,
            name: "head_reach",
        },
        must_clear: &[FLOOR_INLAY, INNERWALL, INNER_PIER],
    },
    KeepOutRow {
        class: WELL_LANE,
        reserved_by: &[WELL_HEAD],
        clearance: "LANE_W",
        source: ClearanceSource::Datum {
            file: FLOOR_PY,
            name: "LANE_W",
        },
        must_clear: &[FLOOR_INLAY, INNERWALL, INNER_PIER],
    },
    KeepOutRow {
        class: DECK_OPENING,
        reserved_by: &[STAGE],
        clearance: "TRIM_W",
        source: ClearanceSource::Datum {
            file: STAGE_PY,
            name: "TRIM_W",
        },
        must_clear: &[STAGE, DJ_SETS],
    },
    KeepOutRow {
        class: STAIR_GUARD,
        reserved_by: &[STAGE],
        clearance: TRIM_W_PLUS_SHOE_D,
        source: ClearanceSource::Datum {
            file: STAGE_PY,
            name: "TRIM_W + SHOE_D",
        },
        must_clear: &[STAGE, DJ_SETS],
    },
    KeepOutRow {
        class: LOBBY_PANEL,
        reserved_by: &[ENTRANCE],
        clearance: "REVEAL",
        source: ClearanceSource::Kit(&LOBBY_REVEAL_PATH),
        must_clear: &[LOBBY_CEILING],
    },
    KeepOutRow {
        class: JOINT_LANE,
        reserved_by: &[SCREENS],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[
            DRUM_BAY,
            END_SCREEN,
            WALL_BASE,
            WALL_BASE_CORE,
            FLOOR_RING,
            INNERWALL,
            INNER_PIER,
            WALL_LOUVRE,
            WALL_BAND,
            WALL_PANE,
        ],
    },
    KeepOutRow {
        class: WALL_PIER_CLASS,
        reserved_by: &[WALL_GRID, WALL_PIER],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[
            DRUM_BAY,
            WALL_BASE,
            END_SCREEN,
            WALL_BAND,
            WALL_LOUVRE,
            WALL_PANE,
            FORK_FOOT,
        ],
    },
    KeepOutRow {
        class: WALL_RING_CAP,
        reserved_by: &[WALL_RING],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[FORK_FOOT],
    },
    KeepOutRow {
        class: WALL_STRUCTURE,
        reserved_by: &[WALL_JOINT_BEAM, WALL_ARCH, WALL_FORK_SADDLE],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[WALL_LOUVRE, WALL_PANE, WALL_BAND],
    },
    KeepOutRow {
        class: LOUVRE,
        reserved_by: &[WALL_LOUVRE],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &[WALL_PANE],
    },
    KeepOutRow {
        class: FORK_LIGHT,
        reserved_by: &[FORK_FOOT, FORK_LINES],
        clearance: "LINE_REVEAL",
        source: ClearanceSource::Datum {
            file: FORKS_PY,
            name: "LINE_REVEAL",
        },
        must_clear: &[FORK_TIE, FORK_GLASS],
    },
];

/// The row of class `name`.
#[must_use]
pub fn row(name: &str) -> Option<&'static KeepOutRow> {
    KEEP_OUT.iter().find(|r| r.class == name)
}

/// The class `name` as a keep-out class; an error when the table has no such class.
pub fn class(name: &str) -> Result<KeepOutClass, StadiumError> {
    let r = row(name).ok_or_else(|| StadiumError::Name(format!("no Stadium keep-out class {name:?}")))?;
    Ok(KeepOutClass::new(r.class)?)
}
