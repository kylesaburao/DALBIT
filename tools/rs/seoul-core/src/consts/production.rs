//! Production's values the Roof reads (`seoul_production_rig.py`).

use crate::consts::source::{PyDatum, PyValue};

/// Production's rig module.
pub const PRODUCTION_RIG_PY: &str = "studio/context/seoul_production_rig.py";

/// Collecting beams' flange plates' reach past each side face (`seoul_production_rig.py:196`).
pub const FLANGE_OUT: f64 = 0.6;
/// Their thickness (`seoul_production_rig.py:197`).
pub const FLANGE_T: f64 = 0.5;
/// A ring's first polygon corner's plan angle about the ring's centre, degrees (`seoul_production_rig.py:206`).
pub const RING_PHASE: f64 = 0.0;
/// The radial trusses' envelope role (`seoul_production_rig.py:557`).
pub const ENVELOPE_TRUSS: &str = "radial_truss";

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: PRODUCTION_RIG_PY,
        line,
        item: None,
        value,
    }
}

/// Every datum above with its Python line.
pub const DATUMS: &[PyDatum] = &[
    at("FLANGE_OUT", 196, PyValue::Float(FLANGE_OUT)),
    at("FLANGE_T", 197, PyValue::Float(FLANGE_T)),
    at("RING_PHASE", 206, PyValue::Float(RING_PHASE)),
    at("ENVELOPE_TRUSS", 557, PyValue::Str(ENVELOPE_TRUSS)),
];
