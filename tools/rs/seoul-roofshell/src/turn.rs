//! Bearings round a whole turn as `seoul_roof_geom.py` keeps them: [`TURN`], [`wrap`] and [`ccw_from`], over Python's
//! float `%` ([`geom::pymath::py_mod`]), so bearings and the K table's cycles round as they do in the Python.

use geom::pymath::py_mod;

/// A whole turn (`TURN`, `seoul_roof_geom.py:94`: `2.0 * math.pi`).
pub const TURN: f64 = std::f64::consts::TAU;

/// `wrap(a)`: an angle in [0, TURN).
#[must_use]
pub fn wrap(a: f64) -> f64 {
    py_mod(a, TURN)
}

/// `ccw_from(a0, a)`: how far `a` lies counter-clockwise of `a0`, in [0, TURN).
#[must_use]
pub fn ccw_from(a0: f64, a: f64) -> f64 {
    py_mod(a - a0, TURN)
}
