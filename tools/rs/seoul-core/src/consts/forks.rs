//! The fork family's names, its reach and the lit faces' front depth that the Roof and the core keep-outs read
//! (`studio/context/seoul_stadium_wall_forks.py`).

use crate::consts::roof_dims::RoofDims;
use crate::consts::source::{PyDatum, PyValue};

/// The forks' module.
pub const FORKS_PY: &str = "studio/context/seoul_stadium_wall_forks.py";

/// The fork family's names the Roof reads (`seoul_stadium_wall_forks.Family`'s fields).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Family {
    /// Every fork row sits in a model whose name starts with this (`MODEL_PREFIX`).
    pub model_prefix: &'static str,
    /// The only component that may touch a mouth's edge beam's rows (`TOP_SHOE`).
    pub top_shoe: &'static str,
}

/// The fork family (`FAMILY`, `seoul_stadium_wall_forks.py:134`).
pub const FAMILY: Family = Family {
    model_prefix: "WallFork",
    top_shoe: "fork_top_shoe",
};
/// `Family`'s field positions of the two.
const MODEL_PREFIX_ITEM: usize = 0;
const TOP_SHOE_ITEM: usize = 16;
/// `fork_clearances`' rib key (`seoul_stadium_wall_forks.py:146`).
pub const RIB_CLEAR: &str = "rib_clear";
/// `fork_clearances`' tower-edge key (`seoul_stadium_wall_forks.py:146`).
pub const TOWER_EDGE_CLEAR: &str = "tower_edge_clear";
/// How far `fork_clearances` looks (`REACH = rdims.OPEN_BAND_MIN`, `seoul_stadium_wall_forks.py:166`).
pub const REACH: f64 = RoofDims::OPEN_BAND_MIN;
/// The space under a lit face is looked at this far down (`FRONT_DEPTH = REACH`, `seoul_stadium_wall_forks.py:176`).
pub const FRONT_DEPTH: f64 = REACH;

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: FORKS_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    PyDatum {
        item: Some(MODEL_PREFIX_ITEM),
        ..at("FAMILY", 134, PyValue::Str(FAMILY.model_prefix))
    },
    PyDatum {
        item: Some(TOP_SHOE_ITEM),
        ..at("FAMILY", 134, PyValue::Str(FAMILY.top_shoe))
    },
    at("RIB_CLEAR", 146, PyValue::Str(RIB_CLEAR)),
    at("TOWER_EDGE_CLEAR", 146, PyValue::Str(TOWER_EDGE_CLEAR)),
    at("REACH", 166, PyValue::Expr("rdims.OPEN_BAND_MIN")),
    at("FRONT_DEPTH", 176, PyValue::Expr("REACH")),
];
