//! The deck's values (`seoul_roof_deck_base.py`): its Python constants under their names, the Kit.Detail values it reads
//! ([`kit_sources`], [`DeckRules`]) and the values derived from them as the Python derives them, and a board's sizes
//! ([`Sizes`]). The shared lift floor `LIFT_THIN_MIN` is `crate::rise`'s (the skin reads it too).

use graph::{BuildError, BuildInputs, SourceId};
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_TOL_PATH, SEAM_W_PATH};
use seoul_core::consts::{PyDatum, PyValue, RoofDims};
use seoul_core::sources::{kit_number_from, kit_path};
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;

/// The module's Python file.
pub const DECK_BASE_PY: &str = "studio/context/seoul_roof_deck_base.py";

/// The first family's bays (`PASS_FAN`, `seoul_roof_deck_base.py:33`).
pub const PASS_FAN: u32 = 0;
/// The strips past the family's last rib (`PASS_STRIP`, `:33`).
pub const PASS_STRIP: u32 = 1;
/// S strays at most this share of `DECK_T` from a board's plane (`DECK_SAG_SHARE`, `:42`).
pub const DECK_SAG_SHARE: f64 = 0.5;
/// A board at most this long along its run (`BOARD_L`, `:44`).
pub const BOARD_L: f64 = 16.0;
/// A board splits for S's curve no shorter than this (`BOARD_MIN`, `:45`).
pub const BOARD_MIN: f64 = 4.0;
/// S sampled on this many steps each way over a board's footprint (`FIT_GRID`, `:46`).
pub const FIT_GRID: usize = 8;
/// Rounds of splitting a run's boards for S's curve (`SPLIT_ROUNDS`, `:47`; design row C4 keeps the halving).
pub const SPLIT_ROUNDS: usize = 8;
/// The crown hub's circle in chords of at most this bearing, circumscribed (`HUB_STEP_DEG`, `:52`).
pub const HUB_STEP_DEG: f64 = 15.0;
/// Faces closer to parallel than this join by a step, not a mitre (`MITER_MIN_DEG`, `:53`).
pub const MITER_MIN_DEG: f64 = 1.0;
/// An open end of a board's window (`BIG`, `:56`).
pub const BIG: f64 = 1.0e6;
/// A board at least this share of a joint member's aspect long for its width shares its end lines (`CHAIN_SHARE`,
/// `:61`).
pub const CHAIN_SHARE: f64 = 0.5;
/// A chord L long on a curve bending k per stud stands k L^2 / this off it (`SAGITTA_DIV`, `:64`).
pub const SAGITTA_DIV: f64 = 8.0;
/// A skin plate's dip under the boards' line, in `COPLANAR_SET`s (`SKIN_DIP = 3 * COPLANAR_SET`, `:70`).
pub const SKIN_DIP_SETS: f64 = 3.0;
/// The fit's spare layer, in `LAYER_TOL`s (`FIT_MARGIN = 2 * LAYER_TOL`, `:77`).
pub const FIT_MARGIN_TOLS: f64 = 2.0;
/// The fit's settle step, as a share of `JOINT_TOL` (`FIT_TOL = JOINT_TOL / 10`, `:76`).
pub const FIT_TOL_DIV: f64 = 10.0;
/// A cover face's depth inside its lobe boundary at a member (`MEMBER_DEPTH`, `:81`).
pub const MEMBER_DEPTH: f64 = 0.0;
/// A tower edge's cover face depth, in `COPLANAR_SET`s (`TOWER_DEPTH = 4 * COPLANAR_SET`, `:82`).
pub const TOWER_DEPTH_SETS: f64 = 4.0;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("PASS_FAN", 33, Some(0), PyValue::Int(PASS_FAN as i64)),
    datum("PASS_STRIP", 33, Some(1), PyValue::Int(PASS_STRIP as i64)),
    datum("DECK_SAG_SHARE", 42, None, PyValue::Float(DECK_SAG_SHARE)),
    datum("BOARD_L", 44, None, PyValue::Float(BOARD_L)),
    datum("BOARD_MIN", 45, None, PyValue::Float(BOARD_MIN)),
    datum("FIT_GRID", 46, None, PyValue::Int(FIT_GRID as i64)),
    datum("SPLIT_ROUNDS", 47, None, PyValue::Int(SPLIT_ROUNDS as i64)),
    datum("HUB_STEP_DEG", 52, None, PyValue::Float(HUB_STEP_DEG)),
    datum("MITER_MIN_DEG", 53, None, PyValue::Float(MITER_MIN_DEG)),
    datum("BIG", 56, None, PyValue::Float(BIG)),
    datum("CHAIN_SHARE", 61, None, PyValue::Float(CHAIN_SHARE)),
    datum("SAGITTA_DIV", 64, None, PyValue::Float(SAGITTA_DIV)),
    datum("MEMBER_DEPTH", 81, None, PyValue::Float(MEMBER_DEPTH)),
];

/// The derived values' Python expressions, for the drift test: (name, line, expression).
pub const DERIVED: &[(&str, usize, &str)] = &[
    ("SKIN_DIP", 70, "3 * COPLANAR_SET"),
    ("FIT_TOL", 76, "JOINT_TOL / 10"),
    ("FIT_MARGIN", 77, "2 * LAYER_TOL"),
    ("TOWER_DEPTH", 82, "4 * COPLANAR_SET"),
];

const fn datum(name: &'static str, line: usize, item: Option<usize>, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: DECK_BASE_PY,
        line,
        item,
        value,
    }
}

/// The Kit.Detail values the deck reads.
pub const KIT_PATHS: [&[&str]; 5] = [
    &SEAM_W_PATH,
    &JOINT_TOL_PATH,
    &COPLANAR_SET_PATH,
    &COPLANAR_TOL_PATH,
    &JOINT_ASPECT_PATH,
];

/// The Kit.Detail values the deck reads, as source items.
pub fn kit_sources() -> Result<Vec<SourceId>, RoofError> {
    KIT_PATHS.iter().map(|p| Ok(kit_path(p)?)).collect()
}

/// The deck's rules from Kit.Detail, and what the Python derives from them.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct DeckRules {
    /// `SEAM_W`: a run's sides keep half of it off a rib's centre plane.
    pub seam_w: f64,
    /// `JOINT_TOL` (also `LAYER_TOL` and `LIFT_STEP`).
    pub joint_tol: f64,
    /// `COPLANAR_SET` (also `SLICE_MIN` and `FACE_SET`).
    pub coplanar_set: f64,
    /// `PEN_TOL` (`PENETRATION_TOL = COPLANAR_TOL`).
    pub pen_tol: f64,
    /// `JOINT_ASPECT` (`BAR_ASPECT`).
    pub joint_aspect: f64,
}

impl DeckRules {
    /// The rules from a node's Kit inputs ([`kit_sources`]).
    pub fn from_inputs(inputs: &BuildInputs) -> Result<Self, BuildError> {
        Ok(Self {
            seam_w: kit_number_from(inputs, &SEAM_W_PATH)?,
            joint_tol: kit_number_from(inputs, &JOINT_TOL_PATH)?,
            coplanar_set: kit_number_from(inputs, &COPLANAR_SET_PATH)?,
            pen_tol: kit_number_from(inputs, &COPLANAR_TOL_PATH)?,
            joint_aspect: kit_number_from(inputs, &JOINT_ASPECT_PATH)?,
        })
    }

    /// `SLICE_MIN`: a board piece thinner than this is left out.
    #[must_use]
    pub fn slice_min(&self) -> f64 {
        self.coplanar_set
    }

    /// `FACE_SET`: a board stops this short of a cover face.
    #[must_use]
    pub fn face_set(&self) -> f64 {
        self.coplanar_set
    }

    /// `TOWER_DEPTH`: a tower edge's cover face stands this far inside it.
    #[must_use]
    pub fn tower_depth(&self) -> f64 {
        TOWER_DEPTH_SETS * self.coplanar_set
    }

    /// `SKIN_DIP`: a skin plate's dip under the boards' line.
    #[must_use]
    pub fn skin_dip(&self) -> f64 {
        SKIN_DIP_SETS * self.coplanar_set
    }

    /// `FIT_TOL`: a fit's settle step.
    #[must_use]
    pub fn fit_tol(&self) -> f64 {
        self.joint_tol / FIT_TOL_DIV
    }

    /// `FIT_MARGIN`: the layer the fit keeps spare for S between its samples.
    #[must_use]
    pub fn fit_margin(&self) -> f64 {
        FIT_MARGIN_TOLS * self.joint_tol
    }

    /// `CHAIN_ASPECT`: a board this many times as long as wide shares its end lines.
    #[must_use]
    pub fn chain_aspect(&self) -> f64 {
        CHAIN_SHARE * self.joint_aspect
    }

    /// A board's sizes (`sizes(dims)`).
    #[must_use]
    pub fn sizes(&self) -> Sizes {
        let sag = RoofDims::DECK_T * DECK_SAG_SHARE;
        Sizes {
            t: RoofDims::DECK_T - sag - self.skin_dip(),
            sag,
            rib_w: RoofDims::RIB_W,
            crease: SAGITTA_DIV * sag / (BOARD_MIN * BOARD_MIN),
        }
    }
}

/// A board's sizes (`Sizes`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Sizes {
    /// Its thickness.
    pub t: f64,
    /// S's stray from its plane, at most.
    pub sag: f64,
    /// The rib's width.
    pub rib_w: f64,
    /// S bending more sharply than this (per stud) is a crease.
    pub crease: f64,
}
