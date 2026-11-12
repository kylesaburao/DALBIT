//! The stadium wall's white show lines' naming contract (`studio/context/seoul_stadium_wall_lines.py:73-88`, brief 56
//! items 50 to 59): the drum sectors the runs group by, the strips' Meta group and component, a run's model, and the
//! strips' finish, flags and section. The roles and their run counts are the show runs' ([`crate::consts::show_runs`]).

use crate::consts::roof_dims::RoofDims;
use crate::consts::source::{PyDatum, PyValue};
use crate::consts::stadium::{ARRIVAL, GALLERIES};
use crate::consts::towers::STRIP;
use crate::consts::wall::FULL_TURN;
use crate::rows::names::STREAM_PERSISTENT;

pub use crate::consts::show_runs::STADIUM_GROUP as GROUP;
pub use crate::consts::towers::{LIT, lit_flags, white_finish};

/// The wall lines' module.
pub const WALL_LINES_PY: &str = "studio/context/seoul_stadium_wall_lines.py";

/// Drum sectors per span between the towers' joints (`SECTOR_COUNT = 2 * len(dims.GALLERIES)`).
const SECTORS_PER_SPAN: usize = 2;
/// The drum's sectors: two per span between the towers' joints (`SECTOR_COUNT`).
pub const SECTOR_COUNT: usize = SECTORS_PER_SPAN * GALLERIES.len();
/// Sector 1's counter-clockwise end, on the arrival's axis, archive degrees (`SECTOR_START = dims.ARRIVAL[1]`).
pub const SECTOR_START: f64 = ARRIVAL.deg;
/// A bearing this close to a sector boundary lies on it, degrees (`ANGLE_TOL`).
pub const ANGLE_TOL: f64 = 1e-6;
/// The strips' Meta component (`STRIP_COMPONENT`).
pub const STRIP_COMPONENT: &str = "wall_line";
/// A run's model: its role in PascalCase and its number (`MODEL`, `"WallLine%s%02d"`).
pub const MODEL_PREFIX: &str = "WallLine";
/// [`MODEL_PREFIX`]'s number width (`MODEL`'s `%02d`).
pub const MODEL_DIGITS: usize = 2;
/// `MODEL` as the Python writes it, for the drift test; [`model`] composes it from [`MODEL_PREFIX`] and
/// [`MODEL_DIGITS`].
const MODEL: &str = "WallLine%s%02d";
/// The line models' stream, the forks' (`STREAM = rows.STREAM_PERSISTENT`).
pub const STREAM: &str = STREAM_PERSISTENT;
/// The strip's width, the forks' (`LINE_W = frame_values.STRIP`).
pub const LINE_W: f64 = STRIP;
/// How proud of its face a strip stands, the forks' (`LINE_T = rdims.EDGE_LIGHT_T`).
pub const LINE_T: f64 = RoofDims::EDGE_LIGHT_T;
/// A broad line is this many strips across (items 51 and 56; `BROAD`).
pub const BROAD: f64 = 3.0;
/// A broad line's breadth: the band's height, the arch line's width (`BAND_H = BROAD * LINE_W`).
pub const BAND_H: f64 = BROAD * LINE_W;

/// `SECTOR_DEG = FULL_TURN / SECTOR_COUNT`: a drum sector's span, degrees.
#[must_use]
pub fn sector_deg() -> f64 {
    // a handful of sectors: the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let count = SECTOR_COUNT as f64;
    FULL_TURN / count
}

/// `RING_GALLERIES`: the galleries' keys in `GALLERIES`' order, one tower ring each.
#[must_use]
pub fn ring_galleries() -> [&'static str; 3] {
    GALLERIES.map(|g| g.key)
}

/// A run's model name (`MODEL % (pascal_role, n)`), from its role already in PascalCase.
#[must_use]
pub fn model(pascal_role: &str, n: u32) -> String {
    format!("{MODEL_PREFIX}{pascal_role}{n:0MODEL_DIGITS$}")
}

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: WALL_LINES_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("SECTOR_COUNT", 73, PyValue::Expr("2 * len(dims.GALLERIES)")),
    at("SECTOR_DEG", 74, PyValue::Expr("FULL_TURN / SECTOR_COUNT")),
    at("SECTOR_START", 75, PyValue::Expr("dims.ARRIVAL[1]")),
    at("ANGLE_TOL", 76, PyValue::Float(ANGLE_TOL)),
    at(
        "RING_GALLERIES",
        77,
        PyValue::Expr("tuple(key for key, _, _ in dims.GALLERIES)"),
    ),
    at("GROUP", 80, PyValue::Expr("show_runs.STADIUM_GROUP")),
    at("STRIP_COMPONENT", 81, PyValue::Str(STRIP_COMPONENT)),
    at("MODEL", 82, PyValue::Str(MODEL)),
    at("STREAM", 83, PyValue::Expr("rows.STREAM_PERSISTENT")),
    at("WHITE", 84, PyValue::Expr("frame_values.WHITE")),
    at("LIT", 84, PyValue::Expr("frame_values.LIT")),
    at("LINE_W", 85, PyValue::Expr("frame_values.STRIP")),
    at("LINE_T", 86, PyValue::Expr("rdims.EDGE_LIGHT_T")),
    at("BROAD", 87, PyValue::Float(BROAD)),
    at("BAND_H", 88, PyValue::Expr("BROAD * LINE_W")),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_sectors_and_a_model() {
        assert_eq!(SECTOR_COUNT, 6);
        assert_eq!(sector_deg(), 60.0);
        assert_eq!(
            model("BaseGroove", 1),
            MODEL.replace("%s", "BaseGroove").replace("%02d", "01")
        );
        assert_eq!(ring_galleries(), ["GalleryA", "GalleryB", "GalleryC"]);
    }
}
