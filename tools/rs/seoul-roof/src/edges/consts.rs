//! The edges' own values (`studio/context/seoul_roof_edges.py`'s module constants, under their Python names, with the
//! line each is read from; [`DATUMS`] for the drift test) and the Kit.Detail values they read ([`EdgeKit`], declared
//! inputs of the edge nodes, [`KIT_PATHS`]). The shared roof values are `seoul_core::consts::RoofDims`'.

use graph::BuildInputs;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::consts::{PyDatum, PyValue};
use seoul_core::sources::kit_number_from;
use seoul_core::tolerance::COPLANAR_TOL_PATH;

use crate::joint::{JointRules, PAD_REACH};

/// The edges' Python file.
pub const EDGES_PY: &str = "studio/context/seoul_roof_edges.py";

/// The least gap between two oak lengths at a station, where the bronze core shows (`seoul_roof_edges.py:115`).
pub const JOINT_REVEAL: f64 = 0.6;
/// The core block stands this far inside the oak's faces, each side (`:116`).
pub const CORE_INSET: f64 = 0.6;
/// The bronze end plate at each spring, along the beam (`:117`).
pub const END_PLATE_T: f64 = 0.6;
/// A real line light about this often along a mouth (`:118`).
pub const LIGHT_PITCH: f64 = 36.0;
/// An uplight's bronze housing along the beam (`UPLIGHT_W`, `:119`).
pub const UPLIGHT_W: f64 = 1.2;
/// An uplight's housing out from the beam (`UPLIGHT_D`, `:119`).
pub const UPLIGHT_D: f64 = 0.8;
/// An uplight's housing up (`UPLIGHT_H`, `:119`).
pub const UPLIGHT_H: f64 = 1.0;
/// The housing's foot over the beam's underside (`:120`).
pub const UPLIGHT_LIFT: f64 = 0.4;
/// Passes of the stations' heights over their lengths' pitches (`CENTRE_STEPS`, `:124`; design rule A9: kept).
pub const CENTRE_STEPS: usize = 4;
/// A position read back from the rows, or matched against a peer's (`FIT_TOL`, `:131`).
pub const FIT_TOL: f64 = 1e-3;
/// A tower edge's shortest chord: a rounded corner's slivers join into chords this long (`:132`).
pub const TOWER_CHORD_MIN: f64 = 2.0;
/// The most a joined chord moves the tower edge's plan line off the chain (`:134`).
pub const TOWER_CHORD_SHIFT: f64 = 0.4;
/// An uplight each side of a spine, left then right of its run (`SPINE_SIDES`, `:103`).
pub const SPINE_SIDES: [f64; 2] = [1.0, -1.0];
/// The line lights' face: they light the space under the mouth (`LINE_LIGHT_FACE`, `:93`).
pub const LINE_LIGHT_FACE: &str = "Bottom";
/// The housings' face: the top faces the oak underside (`UPLIGHT_FACE`, `:94`).
pub const UPLIGHT_FACE: &str = "Top";
/// A kit light takes Kit.Light's colour (`NO_COLOUR`, `:95`).
pub const NO_COLOUR: &str = "";
/// A tower's left end (`ROLE_EDGE_L`, `:99`).
pub const ROLE_EDGE_L: &str = "edge_l";
/// A tower's right end (`ROLE_EDGE_R`, `:99`).
pub const ROLE_EDGE_R: &str = "edge_r";
/// A mouth's far end where it runs on into its return (`ROLE_MEET`, `:100`).
pub const ROLE_MEET: &str = "meet";

/// The datum rows of the constants above, for the drift test. The Kit-valued names (`COPLANAR_SET`, `JOINT_TOL`,
/// `JOINT_SECTION`, `LINE_PAD`, `LINE_REVEAL`) are [`EdgeKit`]'s, read as inputs.
pub const DATUMS: &[PyDatum] = &[
    datum("LINE_LIGHT_FACE", 93, PyValue::Str(LINE_LIGHT_FACE)),
    datum("UPLIGHT_FACE", 94, PyValue::Str(UPLIGHT_FACE)),
    datum("NO_COLOUR", 95, PyValue::Str(NO_COLOUR)),
    datum("ROLE_EDGE_L", 99, PyValue::Str(ROLE_EDGE_L)),
    datum("ROLE_EDGE_R", 99, PyValue::Str(ROLE_EDGE_R)),
    datum("ROLE_MEET", 100, PyValue::Str(ROLE_MEET)),
    datum("SPINE_SIDES", 103, PyValue::Expr("(1.0, -1.0)")),
    datum("JOINT_REVEAL", 115, PyValue::Float(JOINT_REVEAL)),
    datum("CORE_INSET", 116, PyValue::Float(CORE_INSET)),
    datum("END_PLATE_T", 117, PyValue::Float(END_PLATE_T)),
    datum("LIGHT_PITCH", 118, PyValue::Float(LIGHT_PITCH)),
    datum("UPLIGHT_W", 119, PyValue::Float(UPLIGHT_W)),
    datum("UPLIGHT_D", 119, PyValue::Float(UPLIGHT_D)),
    datum("UPLIGHT_H", 119, PyValue::Float(UPLIGHT_H)),
    datum("UPLIGHT_LIFT", 120, PyValue::Float(UPLIGHT_LIFT)),
    datum("CENTRE_STEPS", 124, PyValue::Int(CENTRE_STEPS as i64)),
    datum("LINE_PAD", 128, PyValue::Expr("COPLANAR_SET")),
    datum("LINE_REVEAL", 129, PyValue::Expr("COPLANAR_SET")),
    datum("FIT_TOL", 131, PyValue::Float(FIT_TOL)),
    datum("TOWER_CHORD_MIN", 132, PyValue::Float(TOWER_CHORD_MIN)),
    datum("TOWER_CHORD_SHIFT", 134, PyValue::Float(TOWER_CHORD_SHIFT)),
];

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: EDGES_PY,
        line,
        item: None,
        value,
    }
}

/// The Kit paths the edge nodes read, in [`EdgeKit`]'s field order: the binary declares each as a source item.
pub const KIT_PATHS: [&[&str]; 5] = [
    &JOINT_TOL_PATH,
    &COPLANAR_SET_PATH,
    &JOINT_SECTION_PATH,
    &JOINT_ASPECT_PATH,
    &COPLANAR_TOL_PATH,
];

/// The Kit.Detail values the edges read (`seoul_roof_edges.py:125` to `:129`, and `seoul_stadium_checks.COPLANAR_TOL`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EdgeKit {
    /// `JOINT_TOL`: the joints gate's tolerance.
    pub joint_tol: f64,
    /// `COPLANAR_SET`: the uplights' set-off, and the light line's pad (`LINE_PAD`) and end reveal (`LINE_REVEAL`).
    pub coplanar_set: f64,
    /// `JOINT_SECTION`: the corner measure's section share.
    pub joint_section: f64,
    /// `JOINT_ASPECT` (the joint rules carry it; the light line's closers don't read it).
    pub joint_aspect: f64,
    /// `COPLANAR_TOL`: a strip-fill wedge with a leg under it is left out.
    pub coplanar_tol: f64,
}

impl EdgeKit {
    /// The values from a node's declared inputs ([`KIT_PATHS`]).
    pub fn from_inputs(inputs: &BuildInputs) -> Result<Self, graph::BuildError> {
        let [tol, set, section, aspect, coplanar] = KIT_PATHS;
        Ok(Self {
            joint_tol: kit_number_from(inputs, tol)?,
            coplanar_set: kit_number_from(inputs, set)?,
            joint_section: kit_number_from(inputs, section)?,
            joint_aspect: kit_number_from(inputs, aspect)?,
            coplanar_tol: kit_number_from(inputs, coplanar)?,
        })
    }

    /// The light line's end reveal (`LINE_REVEAL = COPLANAR_SET`): its ends stand this far in from the springing
    /// lengths' ends, and a wall shoe keeps this off the line.
    #[must_use]
    pub fn line_reveal(&self) -> f64 {
        self.coplanar_set
    }

    /// The joint rules the light line's corner closers read: a pad `LINE_PAD` (`COPLANAR_SET`) on a side.
    #[must_use]
    pub fn line_rules(&self) -> JointRules {
        JointRules {
            tol: self.joint_tol,
            section: self.joint_section,
            coplanar_set: self.coplanar_set,
            joint_aspect: self.joint_aspect,
            pad_size: self.coplanar_set,
            pad_reach: PAD_REACH,
        }
    }
}
