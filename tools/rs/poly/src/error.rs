//! The crate's one error type. Degenerate input is an error, never a panic, and nothing falls back silently.

use std::fmt;

use geom::GeomError;

/// What went wrong, with the operation that found it (`what`, a short static name such as `"triangulate"`).
#[derive(Clone, Debug, PartialEq)]
pub enum PolyError {
    /// A coordinate or value that must be finite was NaN or infinite.
    NonFinite {
        /// The operation.
        what: &'static str,
    },
    /// Fewer points than the operation needs.
    TooFewPoints {
        /// The operation.
        what: &'static str,
        /// The count given (after repeated and straight-run points are dropped, where the operation drops them).
        count: usize,
    },
    /// A polygon that bounds no area (within the operation's area epsilon).
    ZeroArea {
        /// The operation.
        what: &'static str,
    },
    /// A polygon that must be convex isn't.
    NotConvex {
        /// The operation.
        what: &'static str,
    },
    /// A polygon that must be simple has edges that meet away from their shared corners.
    NotSimple {
        /// The operation.
        what: &'static str,
    },
    /// Ear clipping found no ear: the polygon isn't simple and counter-clockwise.
    NoEar {
        /// The operation.
        what: &'static str,
        /// The corners left when no ear was found.
        left: usize,
    },
    /// A size, distance, tolerance or limit was out of its range.
    InvalidValue {
        /// The operation.
        what: &'static str,
        /// The offending value.
        value: f64,
    },
    /// An offset corner's mitre runs further than the limit allows (a corner too sharp for that offset).
    MitreLimit {
        /// The operation.
        what: &'static str,
        /// The corner's index.
        vertex: usize,
        /// The mitre's length over the offset distance.
        factor: f64,
    },
    /// An inward offset made a side vanish or turn round, or an offset outline crosses itself.
    Collapsed {
        /// The operation.
        what: &'static str,
        /// The side's index (its start corner).
        side: usize,
    },
    /// A polygon that must lie inside another leaves it.
    Outside {
        /// The operation.
        what: &'static str,
    },
    /// Two boundaries cross inside one strip of a strip fill (the strips were cut wrongly; never for valid input).
    StripCross {
        /// The strip's lower y.
        y0: f64,
        /// The strip's upper y.
        y1: f64,
    },
    /// An error from the geometry kernel.
    Geom(GeomError),
}

impl fmt::Display for PolyError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NonFinite { what } => write!(f, "poly: {what}: a value is not finite"),
            Self::TooFewPoints { what, count } => write!(f, "poly: {what}: {count} points, too few"),
            Self::ZeroArea { what } => write!(f, "poly: {what}: the polygon bounds no area"),
            Self::NotConvex { what } => write!(f, "poly: {what}: the polygon isn't convex"),
            Self::NotSimple { what } => write!(f, "poly: {what}: the polygon isn't simple"),
            Self::NoEar { what, left } => {
                write!(
                    f,
                    "poly: {what}: no ear among {left} corners (not a simple CCW polygon)"
                )
            }
            Self::InvalidValue { what, value } => write!(f, "poly: {what}: the value {value} is out of range"),
            Self::MitreLimit { what, vertex, factor } => {
                write!(
                    f,
                    "poly: {what}: corner {vertex}'s mitre is {factor} times the offset, over the limit"
                )
            }
            Self::Collapsed { what, side } => {
                write!(f, "poly: {what}: side {side} vanishes, turns round or crosses another")
            }
            Self::Outside { what } => write!(f, "poly: {what}: the inner polygon leaves the outer one"),
            Self::StripCross { y0, y1 } => write!(f, "poly: strip_fill: boundaries cross in the strip y {y0}..{y1}"),
            Self::Geom(e) => write!(f, "poly: {e}"),
        }
    }
}

impl std::error::Error for PolyError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Geom(e) => Some(e),
            _ => None,
        }
    }
}

impl From<GeomError> for PolyError {
    fn from(e: GeomError) -> Self {
        Self::Geom(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, PolyError>;

/// An error unless every point is finite.
pub(crate) fn finite_points(what: &'static str, points: &[geom::Vec2]) -> Result<()> {
    if points.iter().all(|p| p.x.is_finite() && p.y.is_finite()) {
        Ok(())
    } else {
        Err(PolyError::NonFinite { what })
    }
}

/// `value` when it is finite, else an error naming `what`.
pub(crate) fn finite(what: &'static str, value: f64) -> Result<f64> {
    if value.is_finite() {
        Ok(value)
    } else {
        Err(PolyError::NonFinite { what })
    }
}

/// `value` when it is finite and at least zero, else an error naming `what`.
pub(crate) fn non_negative(what: &'static str, value: f64) -> Result<f64> {
    if finite(what, value)? >= 0.0 {
        Ok(value)
    } else {
        Err(PolyError::InvalidValue { what, value })
    }
}
