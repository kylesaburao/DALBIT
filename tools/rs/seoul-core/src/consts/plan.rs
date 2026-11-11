//! The plan core's constants the Roof reads, each from its one home: [`PLAN_FROM_ARCHIVE`] (the frames'), [`CHUNK`]
//! (the part ledger's) and [`DIGITS`] (the output lattice's decimal places, from `geom`'s `MILLI`).

pub use crate::assemble::ledger::CHUNK;
pub use crate::frames::PLAN_FROM_ARCHIVE;

use crate::consts::source::{PyDatum, PyValue};

/// The plan core's file.
pub const SEOUL_PLAN_PY: &str = "studio/context/seoul_plan.py";
/// The page writer's file.
pub const SEOUL_PLAN_LUAU_PY: &str = "studio/context/seoul_plan_luau.py";
/// Decimal places in the generated tables (`seoul_plan_luau.DIGITS`): log10 of the lattice's thousandths.
pub const DIGITS: u32 = geom::lattice::MILLI.ilog10();

/// The three datums with their Python lines.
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
];
