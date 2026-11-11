//! `studio/context/seoul_stadium_wall_dims.py`'s pier grid, joint line and top shoe values (brief 56, w1's contract)
//! under its names. Bearings archive degrees; member sizes plan studs. The functions over a plan frame (`pier_r`,
//! `joint_line_apothem`, `joint_line`) are the reader's, since they need `ctx`; `COPLANAR_SET` is Kit's
//! ([`crate::consts::kit_refs::COPLANAR_SET_PATH`]).

use geom::pymath::radians;

use crate::consts::seat::SHOE_MARGIN;
use crate::consts::source::{PyDatum, PyValue};
use crate::consts::stadium::{BAY_DEG, RING_PHASE};

/// The wall's values.
pub const WALL_DIMS_PY: &str = "studio/context/seoul_stadium_wall_dims.py";

/// Degrees in a turn (`seoul_stadium_wall_dims.py:48`).
pub const FULL_TURN: f64 = 360.0;
/// The halving of a bay and of the roof's shoe margin.
const HALF: f64 = 2.0;
/// The pier grid's bays per pier (`PIER_PITCH_DEG = 2 * dims.BAY_DEG`, `seoul_stadium_wall_dims.py:52`).
const BAYS_PER_PIER: f64 = 2.0;
/// A pier on every even bay line (`PIER_PITCH_DEG`, `seoul_stadium_wall_dims.py:52`).
pub const PIER_PITCH_DEG: f64 = BAYS_PER_PIER * BAY_DEG;
/// The first pier's bearing (`PIER_PHASE_DEG = dims.RING_PHASE`, `seoul_stadium_wall_dims.py:53`).
pub const PIER_PHASE_DEG: f64 = RING_PHASE;
/// An outer pier's depth along its bearing, plan studs (item 4; `PIER_D`, `seoul_stadium_wall_dims.py:58`).
pub const PIER_D: f64 = 10.0;
/// The bronze shoe's margin past the pier's faces, plan studs (`PIER_SHOE_MARGIN = rdims.SHOE_MARGIN / 2`,
/// `seoul_stadium_wall_dims.py:61`).
pub const PIER_SHOE_MARGIN: f64 = SHOE_MARGIN / HALF;
/// A top shoe's reach along the beam each way (`seoul_stadium_wall_dims.py:91`).
pub const SHOE_REACH_ALONG: f64 = 9.5;
/// The first and last shoe's reach on a beam (`seoul_stadium_wall_dims.py:92`).
pub const SHOE_END_REACH_ALONG: f64 = 14.0;

/// The pier count, the 60-pier rhythm (`PIER_COUNT = round(FULL_TURN / PIER_PITCH_DEG)`,
/// `seoul_stadium_wall_dims.py:54`; Python's round is ties-to-even).
#[must_use]
pub fn pier_count() -> usize {
    let count = (FULL_TURN / PIER_PITCH_DEG).round_ties_even();
    // A whole number of piers far inside usize's range.
    count as usize
}

/// The pier bearings, archive degrees in [0, 360) (`pier_bearings()`, `seoul_stadium_wall_dims.py:102`).
#[must_use]
pub fn pier_bearings() -> Vec<f64> {
    (0..pier_count())
        .map(|n| (PIER_PHASE_DEG + n as f64 * PIER_PITCH_DEG).rem_euclid(FULL_TURN))
        .collect()
}

/// `HALF_FACET = math.radians(dims.BAY_DEG / 2)`: half a facet of the drum's rings, radians.
#[must_use]
pub fn half_facet() -> f64 {
    radians(BAY_DEG / HALF)
}

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: WALL_DIMS_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("FULL_TURN", 48, PyValue::Float(FULL_TURN)),
    at("PIER_PITCH_DEG", 52, PyValue::Expr("2 * dims.BAY_DEG")),
    at("PIER_PHASE_DEG", 53, PyValue::Expr("dims.RING_PHASE")),
    at("PIER_COUNT", 54, PyValue::Expr("round(FULL_TURN / PIER_PITCH_DEG)")),
    at("pier_bearings", 102, PyValue::Function),
    at("SHOE_REACH_ALONG", 91, PyValue::Float(SHOE_REACH_ALONG)),
    at("SHOE_END_REACH_ALONG", 92, PyValue::Float(SHOE_END_REACH_ALONG)),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_pier_grid() {
        assert_eq!(PIER_PITCH_DEG, 6.0);
        assert_eq!(pier_count(), 60);
        assert_eq!(PIER_SHOE_MARGIN, 0.5);
    }
}
