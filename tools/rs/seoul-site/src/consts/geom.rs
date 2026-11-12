//! `studio/context/seoul_landscape_geom.py`'s values ([`GEOM_PY`]). Its functions are ported into `poly` (most of them
//! already are, by name) or into the package that uses them.

use crate::consts::{PyNumber, py};

/// The file.
pub const GEOM_PY: &str = "studio/context/seoul_landscape_geom.py";

/// `MIN_PIECE` (`seoul_landscape_geom.py:33`): a cut piece narrower than this is left out.
pub const MIN_PIECE: f64 = 1.0;
/// `ON_SEGMENT_EPS` (`seoul_landscape_geom.py:34`).
pub const ON_SEGMENT_EPS: f64 = 1e-9;
/// `BOX_SLACK` (`seoul_landscape_geom.py:35`).
pub const BOX_SLACK: f64 = 1e-6;
/// `BAND_EPS` (`seoul_landscape_geom.py:36`).
pub const BAND_EPS: f64 = 1e-6;

/// The values, for the drift test.
pub const NUMBERS: [PyNumber; 4] = [
    py("MIN_PIECE", 33, MIN_PIECE),
    py("ON_SEGMENT_EPS", 34, ON_SEGMENT_EPS),
    py("BOX_SLACK", 35, BOX_SLACK),
    py("BAND_EPS", 36, BAND_EPS),
];
