//! The plan core's constants the sections read, each from its one home: [`PLAN_FROM_ARCHIVE`] (the frames'), [`CHUNK`]
//! (the part ledger's), [`DIGITS`] (the output lattice's decimal places, from `geom`'s `MILLI`), the grand entrance's
//! landmark object ([`ENTRANCE_ID`]) and the tower objects' roles `ctx.ground_objects` leaves out
//! ([`FOUNDATION_ROLE`], [`GALLERY_ROLE`], [`TOWER_MASS_ROLE`]).

pub use crate::assemble::ledger::CHUNK;
pub use crate::frames::PLAN_FROM_ARCHIVE;

use crate::consts::source::{PyDatum, PyValue};

/// The plan core's file.
pub const SEOUL_PLAN_PY: &str = "studio/context/seoul_plan.py";
/// The page writer's file.
pub const SEOUL_PLAN_LUAU_PY: &str = "studio/context/seoul_plan_luau.py";
/// Decimal places in the generated tables (`seoul_plan_luau.DIGITS`): log10 of the lattice's thousandths.
pub const DIGITS: u32 = geom::lattice::MILLI.ilog10();

/// A tower's foundation's role (`FOUNDATION_ROLE`): a tower object.
pub const FOUNDATION_ROLE: &str = "tower_foundation";
/// A podium gallery's role (`GALLERY_ROLE`): a tower object.
pub const GALLERY_ROLE: &str = "podium_gallery";
/// The grand entrance's landmark (`ENTRANCE_ID`): the drum's facade column on the south axis.
pub const ENTRANCE_ID: &str = "stadium.perimeter_column.017";
/// The prefix of a tower mass's role (`TOWER_MASS_ROLE`): a tower object.
pub const TOWER_MASS_ROLE: &str = "tower_mass_";

/// Whether an archive object's role is a tower's (`is_tower_object`, `seoul_plan.py:430`): a foundation, a gallery
/// or a mass, which the footprints stand for.
#[must_use]
pub fn is_tower_role(role: &str) -> bool {
    role == FOUNDATION_ROLE || role == GALLERY_ROLE || role.starts_with(TOWER_MASS_ROLE)
}

/// The datums with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    PyDatum {
        name: "CHUNK",
        file: SEOUL_PLAN_PY,
        line: 200,
        item: None,
        value: PyValue::Int(CHUNK as i64),
    },
    PyDatum {
        name: "PLAN_FROM_ARCHIVE",
        file: SEOUL_PLAN_PY,
        line: 204,
        item: None,
        value: PyValue::Float(PLAN_FROM_ARCHIVE),
    },
    PyDatum {
        name: "DIGITS",
        file: SEOUL_PLAN_LUAU_PY,
        line: 79,
        item: None,
        value: PyValue::Int(DIGITS as i64),
    },
    PyDatum {
        name: "FOUNDATION_ROLE",
        file: SEOUL_PLAN_PY,
        line: 194,
        item: None,
        value: PyValue::Str(FOUNDATION_ROLE),
    },
    PyDatum {
        name: "GALLERY_ROLE",
        file: SEOUL_PLAN_PY,
        line: 195,
        item: None,
        value: PyValue::Str(GALLERY_ROLE),
    },
    PyDatum {
        name: "ENTRANCE_ID",
        file: SEOUL_PLAN_PY,
        line: 208,
        item: None,
        value: PyValue::Str(ENTRANCE_ID),
    },
    PyDatum {
        name: "TOWER_MASS_ROLE",
        file: SEOUL_PLAN_PY,
        line: 213,
        item: None,
        value: PyValue::Str(TOWER_MASS_ROLE),
    },
];
