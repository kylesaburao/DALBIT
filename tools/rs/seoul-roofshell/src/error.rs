//! The crate's one error type: `seoul_roof_geom`'s and `seoul_roof_edge_slides`' ValueErrors, typed.

use std::fmt;

/// What went wrong.
#[derive(Clone, Debug, PartialEq)]
pub enum ShellError {
    /// A ray from the root misses a chain (`the ray at %g misses the tower edge`).
    RayMisses {
        /// The bearing.
        theta: f64,
    },
    /// A bearing in no sector.
    NoSector {
        /// The bearing.
        theta: f64,
    },
    /// The shell has no seats, or a seat an empty edge chain.
    NoSeats,
    /// An arrival axis without a landing gap.
    NoLandingGap,
    /// No mouth's middle on the arrival axis.
    NoArrivalMouth {
        /// The axis.
        axis: f64,
    },
    /// The tower edge rounds no exposed member's corner the landing gap off it.
    NoLanding {
        /// The gap.
        gap: f64,
    },
    /// The return runs away from or along the arrival face.
    AlongFace,
    /// The return's landing lies at or past the tower's spine.
    PastSpine,
    /// A mouth with no return asked for its return.
    NoReturn {
        /// The mouth.
        mouth: usize,
    },
    /// A direction of no length.
    ZeroLength {
        /// Where.
        what: &'static str,
    },
    /// No stretch holds a housing centred at x whole.
    NoStretch {
        /// The position along the beam.
        x: f64,
    },
    /// An index out of range (a seat, mouth or span key).
    Index {
        /// What was indexed.
        what: &'static str,
        /// The index.
        index: usize,
    },
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, ShellError>;

impl fmt::Display for ShellError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::RayMisses { theta } => write!(f, "seoul-roofshell: the ray at {theta} misses the chain"),
            Self::NoSector { theta } => write!(f, "seoul-roofshell: bearing {theta} lies in no sector"),
            Self::NoSeats => write!(f, "seoul-roofshell: no seats, or a seat with no edge"),
            Self::NoLandingGap => write!(f, "seoul-roofshell: an arrival axis needs a landing gap"),
            Self::NoArrivalMouth { axis } => {
                write!(f, "seoul-roofshell: no mouth's middle lies on the arrival axis {axis}")
            }
            Self::NoLanding { gap } => {
                write!(
                    f,
                    "seoul-roofshell: the tower edge rounds no exposed member's corner {gap} off it"
                )
            }
            Self::AlongFace => write!(
                f,
                "seoul-roofshell: the return runs away from or along its arrival face"
            ),
            Self::PastSpine => write!(
                f,
                "seoul-roofshell: the return's landing lies at or past the tower's spine"
            ),
            Self::NoReturn { mouth } => write!(f, "seoul-roofshell: mouth {mouth} has no return"),
            Self::ZeroLength { what } => write!(f, "seoul-roofshell: {what}: a direction of no length"),
            Self::NoStretch { x } => write!(f, "seoul-roofshell: no stretch holds a housing at {x}"),
            Self::Index { what, index } => write!(f, "seoul-roofshell: no {what} {index}"),
        }
    }
}

impl std::error::Error for ShellError {}
