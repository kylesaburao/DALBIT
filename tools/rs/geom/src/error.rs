//! The kernel's one error type. Every fallible operation returns it; nothing panics and nothing falls back silently.

use std::fmt;

/// What went wrong, with the operation that found it (`what`, a short static name such as `"Vec3::normalise"`).
#[derive(Clone, Debug, PartialEq)]
pub enum GeomError {
    /// A value that must be finite was NaN or infinite.
    NonFinite {
        /// The operation.
        what: &'static str,
    },
    /// A direction, segment or axis had no length.
    ZeroLength {
        /// The operation.
        what: &'static str,
    },
    /// A size, radius, clearance, tolerance or length was negative, zero where it must be positive, or out of range.
    InvalidValue {
        /// The operation.
        what: &'static str,
        /// The offending value.
        value: f64,
    },
    /// A value doesn't fit the output lattice's integer range.
    LatticeRange {
        /// The value.
        value: f64,
    },
    /// A box whose minimum exceeds its maximum on some axis.
    InvertedAabb,
    /// Points that bound no volume (fewer than four, or all on one plane), or planes that bound no volume.
    Degenerate {
        /// The operation.
        what: &'static str,
    },
    /// More points than the operation's named cap.
    TooManyPoints {
        /// The operation.
        what: &'static str,
        /// The count given.
        count: usize,
        /// The cap.
        cap: usize,
    },
    /// A polygon that must be convex isn't.
    NotConvex,
    /// An operation that needs a polyhedral solid got a ball or a capsule.
    NotPolyhedral {
        /// The operation.
        what: &'static str,
    },
    /// An iterative method reached its iteration cap without meeting its tolerance.
    NoConvergence {
        /// The operation.
        what: &'static str,
        /// The cap reached.
        iterations: usize,
    },
}

impl fmt::Display for GeomError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NonFinite { what } => write!(f, "geom: {what}: a value is not finite"),
            Self::ZeroLength { what } => write!(f, "geom: {what}: a zero-length direction"),
            Self::InvalidValue { what, value } => write!(f, "geom: {what}: the value {value} is out of range"),
            Self::LatticeRange { value } => write!(f, "geom: lattice: {value} doesn't fit the lattice"),
            Self::InvertedAabb => write!(f, "geom: Aabb3: a minimum exceeds its maximum"),
            Self::Degenerate { what } => write!(f, "geom: {what}: the input bounds no volume"),
            Self::TooManyPoints { what, count, cap } => {
                write!(f, "geom: {what}: {count} points, over the cap of {cap}")
            }
            Self::NotConvex => write!(f, "geom: Prism: the polygon isn't convex"),
            Self::NotPolyhedral { what } => write!(f, "geom: {what}: a ball or capsule has no faces"),
            Self::NoConvergence { what, iterations } => {
                write!(f, "geom: {what}: no convergence in {iterations} iterations")
            }
        }
    }
}

impl std::error::Error for GeomError {}

/// The kernel's result.
pub type Result<T> = std::result::Result<T, GeomError>;

/// `value` when it is finite, else [`GeomError::NonFinite`] naming `what`.
pub(crate) fn finite(what: &'static str, value: f64) -> Result<f64> {
    if value.is_finite() {
        Ok(value)
    } else {
        Err(GeomError::NonFinite { what })
    }
}

/// `value` when it is finite and at least zero, else an error naming `what`.
pub(crate) fn non_negative(what: &'static str, value: f64) -> Result<f64> {
    if finite(what, value)? >= 0.0 {
        Ok(value)
    } else {
        Err(GeomError::InvalidValue { what, value })
    }
}

/// `value` when it is finite and above zero, else an error naming `what`.
pub(crate) fn positive(what: &'static str, value: f64) -> Result<f64> {
    if finite(what, value)? > 0.0 {
        Ok(value)
    } else {
        Err(GeomError::InvalidValue { what, value })
    }
}
