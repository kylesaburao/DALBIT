//! The roof skin's values more than one section reads (`studio/context/seoul_roof_skin.py`), under its names. Plan
//! studs and rib pitches; the skin's other values are the Roof's own.

use crate::consts::source::{PyDatum, PyValue};

/// The skin's module.
pub const SKIN_PY: &str = "studio/context/seoul_roof_skin.py";

/// A shingle is at most this many rib pitches long (plan), so it stays on the curved shell (`PIECE_MAX_OF_PITCH`).
pub const PIECE_MAX_OF_PITCH: f64 = 1.5;
/// The shingle's margin left showing round a raised tile: its lip (`RAISED_LIP`).
pub const RAISED_LIP: f64 = 0.15;

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: SKIN_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("PIECE_MAX_OF_PITCH", 110, PyValue::Float(PIECE_MAX_OF_PITCH)),
    at("RAISED_LIP", 120, PyValue::Float(RAISED_LIP)),
];
