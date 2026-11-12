//! The joints gate's corner measure, mirrored, and the closers that hold a turn under it (package P6; design
//! `docs/detail-notes/62/rust-roof.md` sections 3 and 6 rows B4, B5 and B10): pure geometry, values passed in, no rows
//! and no graph. The lattice's mitres and caps, the mouths' light-line bends and the deck's board turns read it.
//!
//! It ports `studio/context/seoul_roof_ribs_corner.py` (which mirrors `Kit.Joint.audit`'s "corner",
//! `studio/build/Kit.luau`) and the pure parts of `seoul_roof_ribs_wedge.py`, with the Python's arithmetic in the
//! Python's order, so the outputs equal the Python's on the same bars. Where the Python would raise (a zero divisor,
//! an empty `min`), the port returns a typed [`JointError`].
//!
//! - [`bar`]: [`Bar`], a block as the gate reads it, and [`Fill`], a bar or wedge that fills probe points.
//! - [`corner`]: the gate's [`Corner`] between two bars ([`corner()`](corner::corner)), its snap, pokes and caps.
//! - [`turn`]: a turn's draw-backs from its pieces' runs and sections ([`backs`](turn::backs)), and its snap.
//! - [`mitre`]: the mitre wedge and the pads ([`Shape`]), the pads' candidate ways in their fixed order
//!   ([`pad_ways`](mitre::pad_ways)) and [`closers`](mitre::closers).
//! - [`clear`]: [`PadClear`](clear::PadClear), the pad choice by `keepout::first_clear` (director decision 8: a
//!   reservation order, never placed then tested in rounds).
//! - [`wedge`]: the lattice's fill wedges, station caps and mitres on a rib's run frames.

pub mod bar;
pub mod clear;
pub mod corner;
pub mod mitre;
pub mod turn;
pub mod wedge;

use std::fmt;

use geom::Vec3;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::consts::{PyDatum, PyValue};

pub use bar::{Bar, Fill};
pub use corner::Corner;
pub use mitre::Shape;

/// The corner module's Python file.
pub const RIBS_CORNER_PY: &str = "studio/context/seoul_roof_ribs_corner.py";

/// A turn whose draw-back cuts a piece back past this share of its length keeps both ends at the mean back
/// (`seoul_roof_ribs_corner.py:87`).
pub const BACK_SHARE: f64 = 0.5;
/// A pad stands at most this share of its piece's thinner side off its face (`seoul_roof_ribs_corner.py:372`).
pub const PAD_REACH: f64 = 0.5;
/// A pad's ways on its face: along either of the face's two axes, either way (`seoul_roof_ribs_corner.py:374`).
pub const PAD_WAYS: usize = 4;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("BACK_SHARE", 87, PyValue::Float(BACK_SHARE)),
    datum("PAD_REACH", 372, PyValue::Float(PAD_REACH)),
    datum("PAD_WAYS", 374, PyValue::Int(PAD_WAYS as i64)),
];

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: RIBS_CORNER_PY,
        line,
        item: None,
        value,
    }
}

/// A rib's section: its width across (`w`) and its depth (`h`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Section {
    /// Across the rib.
    pub w: f64,
    /// Its depth.
    pub h: f64,
}

/// The values a turn's closers read, every one a Kit value or a named constant.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct JointRules {
    /// Kit.Detail's `JOINT_TOL`: the gate's tolerance.
    pub tol: f64,
    /// Kit.Detail's `JOINT_SECTION`: two bars differing in depth by more than this share are no corner.
    pub section: f64,
    /// Kit.Detail's `COPLANAR_SET`: the least piece and the least cap.
    pub coplanar_set: f64,
    /// Kit.Detail's `JOINT_ASPECT`: a block this many times its section is a joint member.
    pub joint_aspect: f64,
    /// A pad's side (the lattice's `PAD`, Kit.Detail's `COPLANAR_SET`, `seoul_roof_ribs_wedge.py:46`).
    pub pad_size: f64,
    /// The share of a piece's thinner side a pad may stand off it ([`PAD_REACH`] unless a caller's thin pieces take
    /// more).
    pub pad_reach: f64,
}

impl JointRules {
    /// The lattice's rules from Kit.Detail: the pad `COPLANAR_SET` on a side and [`PAD_REACH`].
    #[must_use]
    pub fn from_kit(detail: &KitDetail) -> Self {
        Self {
            tol: detail.joint_tol.value,
            section: detail.joint_section.value,
            coplanar_set: detail.coplanar_set.value,
            joint_aspect: detail.joint_aspect.value,
            pad_size: detail.coplanar_set.value,
            pad_reach: PAD_REACH,
        }
    }
}

/// What went wrong where the Python would raise.
#[derive(Debug)]
pub enum JointError {
    /// A zero divisor (the Python's `ZeroDivisionError`): what was being divided.
    ZeroDivisor(&'static str),
    /// A `min` over nothing (the Python's `ValueError`): what was empty.
    Empty(&'static str),
    /// A pad way of `PAD_WAYS` or more.
    BadWay(usize),
    /// A bar read from a part that isn't a box, or from too few corners.
    NotABox(String),
    /// The geometry kernel failed.
    Geom(geom::GeomError),
    /// A keep-out failed.
    KeepOut(keepout::KeepOutError),
}

impl fmt::Display for JointError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::ZeroDivisor(what) => write!(f, "joint: {what} divides by zero"),
            Self::Empty(what) => write!(f, "joint: {what} has nothing to take the least of"),
            Self::BadWay(way) => write!(f, "joint: pad way {way} (a pad has {PAD_WAYS})"),
            Self::NotABox(why) => write!(f, "joint: not a box: {why}"),
            Self::Geom(e) => write!(f, "joint: {e}"),
            Self::KeepOut(e) => write!(f, "joint: {e}"),
        }
    }
}

impl std::error::Error for JointError {}

impl From<geom::GeomError> for JointError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<keepout::KeepOutError> for JointError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

/// The module's result.
pub type Result<T> = std::result::Result<T, JointError>;

/// `a / b`, an error where the Python's float division raises (`b` zero).
pub(crate) fn div(a: f64, b: f64, what: &'static str) -> Result<f64> {
    if b == 0.0 {
        Err(JointError::ZeroDivisor(what))
    } else {
        Ok(a / b)
    }
}

/// Python's `max(a, b)` on floats: `a` unless `b` is greater.
pub(crate) fn py_max(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// Python's `min(a, b)` on floats: `a` unless `b` is less.
pub(crate) fn py_min(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// The corner module's `_unit`: `a` times one over its length.
pub(crate) fn unit(a: Vec3, what: &'static str) -> Result<Vec3> {
    Ok(a * div(1.0, a.length(), what)?)
}

/// Kit's across: `a`'s part square to `u`, unit (`_across`).
pub(crate) fn across(a: Vec3, u: Vec3, what: &'static str) -> Result<Vec3> {
    unit(a - u * a.dot(u), what)
}

/// `o` plus each vector times its factor, term by term (`seoul_roof_ribs_follow._at`).
pub(crate) fn at(o: Vec3, terms: &[(Vec3, f64)]) -> Vec3 {
    terms.iter().fold(o, |p, &(v, k)| p + v * k)
}
