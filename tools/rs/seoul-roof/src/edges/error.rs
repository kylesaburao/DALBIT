//! [`EdgesError`]: what the edges' plan and rows refuse, each where the Python raises (or, for a blocking check of
//! decision 14, where its line would fail).

use std::fmt;

use seoul_core::facts::tower_key::TowerKey;

use crate::joint::JointError;

/// What went wrong.
#[derive(Debug)]
pub enum EdgesError {
    /// The Shell failed (an index, a zero length).
    Shell(seoul_roofshell::ShellError),
    /// A joint (the light line's corner closers) failed.
    Joint(JointError),
    /// A row or element id was refused.
    Core(seoul_core::SeoulError),
    /// The strip fill refused a piece.
    Poly(poly::PolyError),
    /// A vector of no length where a direction was needed: what it was.
    ZeroLength(&'static str),
    /// A springing length with no tangent from its station (the station within half the beam's depth of the plate's
    /// top inner edge, or behind it): the tower and the end's role.
    NoTangent(TowerKey, &'static str),
    /// A springing length that falls from its spring: the tower, the end's role and the pitch in degrees.
    Falls {
        /// The tower.
        tower: TowerKey,
        /// The end's role.
        role: &'static str,
        /// The length's pitch, degrees.
        pitch: f64,
    },
    /// An index past what it indexes, or past the rows' numbers: what it was and the index.
    Index(&'static str, usize),
    /// The arrival mouth asked of a plain mouth's node: its index.
    Arrival(usize),
    /// A mouth that has no return where one was laid.
    NoReturn(usize),
    /// A mouth's uplight with no place clear of the wall's shoes: the model and the housing's number.
    Uplight(String, usize),
    /// A tower edge's chords too short or moved too far: the message.
    Chords(String),
    /// A tower edge's band folding (a chord shorter than its mitres), at its first corner.
    Folds(geom::Vec2),
    /// A tower edge run with no piece between its cuts.
    EmptyRun,
    /// A tower edge leaving the return's landing outside the return: the tower.
    ReturnOutside(TowerKey),
    /// A spine too shallow for its uplights under the ribs: the tower and its depth.
    Shallow(TowerKey, f64),
    /// The shell holds no seat for a tower, or no spine curve was given for it.
    NoTower(TowerKey),
    /// A mouth's end differing from the end frames' (the two are made by the same rule).
    EndFrames(usize),
    /// A blocking check of the producing node failed: its id and message.
    Check(&'static str, String),
}

impl fmt::Display for EdgesError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Shell(e) => write!(f, "edges: {e}"),
            Self::Joint(e) => write!(f, "edges: {e}"),
            Self::Core(e) => write!(f, "edges: {e}"),
            Self::Poly(e) => write!(f, "edges: {e}"),
            Self::ZeroLength(what) => write!(f, "edges: {what} has no length"),
            Self::Falls { tower, role, pitch } => write!(
                f,
                "edges: {tower:?} {role}'s first length falls from its spring (pitch {pitch:.1} degrees)"
            ),
            Self::Index(what, i) => write!(f, "edges: {what} {i} is past its range"),
            Self::NoTangent(t, role) => write!(f, "edges: {t:?} {role}'s first length has no tangent from its station"),
            Self::Arrival(k) => write!(f, "edges: mouth {k} has a return, so the arrival node lays it"),
            Self::NoReturn(k) => write!(f, "edges: mouth {k} has no return"),
            Self::Uplight(name, n) => {
                write!(
                    f,
                    "edges: {name}'s uplight {n} has no place on the beam clear of the wall's shoes"
                )
            }
            Self::Chords(why) => write!(f, "edges: the tower edge's chords {why}"),
            Self::Folds(at) => write!(
                f,
                "edges: the tower edge folds at ({}, {}) (a chord shorter than its mitres)",
                at.x, at.y
            ),
            Self::EmptyRun => f.write_str("edges: a tower edge run between its cuts is empty"),
            Self::ReturnOutside(t) => write!(f, "edges: {t:?}'s edge leaves the return's landing outside the return"),
            Self::Shallow(t, h) => write!(
                f,
                "edges: {t:?}'s spine ({h:.2} deep) is too shallow for its uplights under the ribs"
            ),
            Self::NoTower(t) => write!(f, "edges: no seat or spine curve for {t:?}"),
            Self::EndFrames(k) => write!(f, "edges: mouth {k}'s ends differ from the end frames'"),
            Self::Check(id, message) => write!(f, "{id}: {message}"),
        }
    }
}

impl std::error::Error for EdgesError {}

impl From<seoul_roofshell::ShellError> for EdgesError {
    fn from(e: seoul_roofshell::ShellError) -> Self {
        Self::Shell(e)
    }
}

impl From<JointError> for EdgesError {
    fn from(e: JointError) -> Self {
        Self::Joint(e)
    }
}

impl From<seoul_core::SeoulError> for EdgesError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<poly::PolyError> for EdgesError {
    fn from(e: poly::PolyError) -> Self {
        Self::Poly(e)
    }
}

impl From<geom::GeomError> for EdgesError {
    fn from(e: geom::GeomError) -> Self {
        Self::Joint(JointError::Geom(e))
    }
}

/// The edges' result.
pub type Result<T> = std::result::Result<T, EdgesError>;
