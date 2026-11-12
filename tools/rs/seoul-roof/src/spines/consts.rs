//! The spines' ported constants, each under its Python name with its file and line (the drift test,
//! `tests/spines_consts.rs`, reads the Python through `pysource`), and [`SpineRules`], the Kit.Detail values the
//! spines read as source inputs.

use graph::{BuildError, BuildInputs, SourceId};
use seoul_core::consts::PyValue;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::consts::source::PyDatum;
use seoul_core::sources::{kit_number_from, kit_path};
use seoul_core::tolerance::COPLANAR_TOL_PATH;

use crate::error::RoofError;

/// The spines' module.
pub const SPINES_PY: &str = "studio/context/seoul_roof_spines.py";
/// The roof's facade, which owns the curves.
pub const ROOF_PY: &str = "studio/context/seoul_roof.py";
/// The roof's dimensions.
pub const DIMS_PY: &str = "studio/context/seoul_roof_dims.py";

/// `SPINE_SAMPLES` (`seoul_roof.py:143`): intervals of a spine's curve from the roof's edge to the stage's centre.
pub const SPINE_SAMPLES: usize = 32;
/// `SPINE_OVER_S` (`seoul_roof.py:144`): a spine's top stands at most this over S.
pub const SPINE_OVER_S: f64 = 0.005;
/// `SPINE_UNDER_AT` (`seoul_roof.py:146`): the shares along a chord the drop under S measures at.
pub const SPINE_UNDER_AT: [f64; 5] = [0.0, 0.25, 0.5, 0.75, 1.0];
/// `FIT_TOL` (`seoul_roof_dims.py:111`): the end plate's thickness along the spine, and the bisection's step the
/// Python cut stops at.
pub const FIT_TOL: f64 = 1e-3;

/// `PANEL_PITCH` (`seoul_roof_spines.py:96`): a record interval is cut into bays at most this long (plan).
pub const PANEL_PITCH: f64 = 9.0;
/// `MIN_BAY` (`:97`): no bay shorter than this (plan).
pub const MIN_BAY: f64 = 2.0;
/// `JOINT_W` (`:98`): the bronze band about each inner panel point (plan).
pub const JOINT_W: f64 = 1.0;
/// `END_PLATE_T` (`:99`): the end plate on the spring's bearing face (plan).
pub const END_PLATE_T: f64 = 0.5;
/// `CHORD_H` (`:100`): each chord's plumb depth.
pub const CHORD_H: f64 = 1.6;
/// `GUSSET_T` (`:101`): the steel between the chords' sides and the oak.
pub const GUSSET_T: f64 = 0.25;
/// `VERTICAL_W` (`:102`): a vertical's width along the spine (plan).
pub const VERTICAL_W: f64 = 0.8;
/// `DIAGONAL_D` (`:103`): a diagonal's depth square to its own line.
pub const DIAGONAL_D: f64 = 0.8;
/// `BOLTS_PER_SIDE` (`:104`): brass bolt caps on each gusset in its joint band.
pub const BOLTS_PER_SIDE: usize = 3;
/// `BOLT_SPREAD` (`:105`): the column's outer caps at this share of the core's half-depth from the centre line.
pub const BOLT_SPREAD: f64 = 0.6;
/// `SOFFIT_BOLT_AT` (`:106`): each soffit cap this share of JOINT_W from the panel point.
pub const SOFFIT_BOLT_AT: f64 = 0.25;
/// `FIT_STEPS` (`:107`): passes settling the web's work points.
pub const FIT_STEPS: usize = 40;
/// `SPINE_MODEL_BAYS` (`:108`): bays per model.
pub const SPINE_MODEL_BAYS: usize = 16;
/// `HUB_R` (`:111`): the hexagonal hub's apothem.
pub const HUB_R: f64 = 5.0;
/// `HUB_FACES` (`:112`).
pub const HUB_FACES: usize = 6;
/// `HUB_DROP` (`:113`): the hub's foot under the spines' soffits.
pub const HUB_DROP: f64 = 2.0;
/// `HUB_BOSS_D` (`:114`): the bronze boss's diameter.
pub const HUB_BOSS_D: f64 = 6.0;
/// `HUB_BOSS_H` (`:114`): its height.
pub const HUB_BOSS_H: f64 = 1.2;
/// `HUB_MEDALLION_D` (`:115`): the brass medallion's diameter.
pub const HUB_MEDALLION_D: f64 = 3.0;
/// `HUB_MEDALLION_H` (`:115`): its height.
pub const HUB_MEDALLION_H: f64 = 0.3;
/// `HUB_BOLTS` (`:116`): brass bolt caps round the boss.
pub const HUB_BOLTS: usize = 6;
/// `HUB_BOLT_R` (`:117`): their radius about the centre.
pub const HUB_BOLT_R: f64 = 4.0;
/// `PLACEMENT` (`:123`): the spines' Meta placement.
pub const PLACEMENT: &str = "spine";
/// `END_BAY` (`:126`): the spring end's bay number in its sourceId.
pub const END_BAY: u32 = 0;
/// `EPS` (`:142`): plan lengths closer than this are equal.
pub const EPS: f64 = 1e-9;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("SPINE_SAMPLES", ROOF_PY, 143, None, PyValue::Int(32)),
    datum("SPINE_OVER_S", ROOF_PY, 144, None, PyValue::Float(SPINE_OVER_S)),
    datum("FIT_TOL", DIMS_PY, 111, None, PyValue::Float(FIT_TOL)),
    datum("PANEL_PITCH", SPINES_PY, 96, None, PyValue::Float(PANEL_PITCH)),
    datum("MIN_BAY", SPINES_PY, 97, None, PyValue::Float(MIN_BAY)),
    datum("JOINT_W", SPINES_PY, 98, None, PyValue::Float(JOINT_W)),
    datum("END_PLATE_T", SPINES_PY, 99, None, PyValue::Float(END_PLATE_T)),
    datum("CHORD_H", SPINES_PY, 100, None, PyValue::Float(CHORD_H)),
    datum("GUSSET_T", SPINES_PY, 101, None, PyValue::Float(GUSSET_T)),
    datum("VERTICAL_W", SPINES_PY, 102, None, PyValue::Float(VERTICAL_W)),
    datum("DIAGONAL_D", SPINES_PY, 103, None, PyValue::Float(DIAGONAL_D)),
    datum("BOLTS_PER_SIDE", SPINES_PY, 104, None, PyValue::Int(3)),
    datum("BOLT_SPREAD", SPINES_PY, 105, None, PyValue::Float(BOLT_SPREAD)),
    datum("SOFFIT_BOLT_AT", SPINES_PY, 106, None, PyValue::Float(SOFFIT_BOLT_AT)),
    datum("FIT_STEPS", SPINES_PY, 107, None, PyValue::Int(40)),
    datum("SPINE_MODEL_BAYS", SPINES_PY, 108, None, PyValue::Int(16)),
    datum("HUB_R", SPINES_PY, 111, None, PyValue::Float(HUB_R)),
    datum("HUB_FACES", SPINES_PY, 112, None, PyValue::Int(6)),
    datum("HUB_DROP", SPINES_PY, 113, None, PyValue::Float(HUB_DROP)),
    datum("HUB_BOSS_D", SPINES_PY, 114, Some(0), PyValue::Float(HUB_BOSS_D)),
    datum("HUB_BOSS_H", SPINES_PY, 114, Some(1), PyValue::Float(HUB_BOSS_H)),
    datum(
        "HUB_MEDALLION_D",
        SPINES_PY,
        115,
        Some(0),
        PyValue::Float(HUB_MEDALLION_D),
    ),
    datum(
        "HUB_MEDALLION_H",
        SPINES_PY,
        115,
        Some(1),
        PyValue::Float(HUB_MEDALLION_H),
    ),
    datum("HUB_BOLTS", SPINES_PY, 116, None, PyValue::Int(6)),
    datum("HUB_BOLT_R", SPINES_PY, 117, None, PyValue::Float(HUB_BOLT_R)),
    datum("PLACEMENT", SPINES_PY, 123, None, PyValue::Str(PLACEMENT)),
    datum("END_BAY", SPINES_PY, 126, None, PyValue::Int(0)),
    datum("EPS", SPINES_PY, 142, None, PyValue::Float(EPS)),
];

const fn datum(name: &'static str, file: &'static str, line: usize, item: Option<usize>, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file,
        line,
        item,
        value,
    }
}

/// The Kit.Detail values the spines read (the Python's `JOINT_TOL`, `COPLANAR_TOL` and `COPLANAR_SET`,
/// `seoul_roof_spines.py:91`-`93`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SpineRules {
    /// `JOINT_TOL`: a record point this far off the spring's line still lies on it.
    pub joint_tol: f64,
    /// `COPLANAR_TOL`: a wedge leg or a diagonal shorter than this isn't written.
    pub coplanar_tol: f64,
    /// `COPLANAR_SET`: the web's set-in from the chords' sides and the work points' clearance.
    pub coplanar_set: f64,
}

/// The Kit paths [`SpineRules`] reads, in its fields' order.
pub const RULE_PATHS: [&[&str]; 3] = [&JOINT_TOL_PATH, &COPLANAR_TOL_PATH, &COPLANAR_SET_PATH];

impl SpineRules {
    /// The source ids of [`RULE_PATHS`], the inputs a spine node declares.
    pub fn sources() -> Result<Vec<SourceId>, RoofError> {
        RULE_PATHS.iter().map(|p| Ok(kit_path(p)?)).collect()
    }

    /// The rules from a build's inputs.
    pub fn from_inputs(inputs: &BuildInputs) -> Result<Self, BuildError> {
        Ok(Self {
            joint_tol: kit_number_from(inputs, &JOINT_TOL_PATH)?,
            coplanar_tol: kit_number_from(inputs, &COPLANAR_TOL_PATH)?,
            coplanar_set: kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        })
    }
}
