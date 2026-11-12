//! The roof edges' values the Stadium's forks read with the Roof (`studio/context/seoul_roof_edges.py`), under its
//! names. Plan studs; the line lights' kind is Kit's ([`crate::consts::kit_refs::LINE_LIGHT_KIND`]). The edges' other
//! values are the Roof's own.

pub use crate::consts::kit_refs::ROOF_EDGES_PY;
use crate::consts::source::{PyDatum, PyValue};

/// The line lights' face: they light the space under the mouth (`LINE_LIGHT_FACE`).
pub const LINE_LIGHT_FACE: &str = "Bottom";
/// A kit light takes Kit.Light's colour (`NO_COLOUR`).
pub const NO_COLOUR: &str = "";
/// The least gap between two oak lengths at a station, where the bronze core shows (`JOINT_REVEAL`).
pub const JOINT_REVEAL: f64 = 0.6;
/// The core block stands this far inside the oak's faces, each side (`CORE_INSET`).
pub const CORE_INSET: f64 = 0.6;
/// A real line light about this often along a mouth (`LIGHT_PITCH`).
pub const LIGHT_PITCH: f64 = 36.0;

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: ROOF_EDGES_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("LINE_LIGHT_FACE", 91, PyValue::Str(LINE_LIGHT_FACE)),
    at("NO_COLOUR", 93, PyValue::Str(NO_COLOUR)),
    at("JOINT_REVEAL", 113, PyValue::Float(JOINT_REVEAL)),
    at("CORE_INSET", 114, PyValue::Float(CORE_INSET)),
    at("LIGHT_PITCH", 116, PyValue::Float(LIGHT_PITCH)),
];
