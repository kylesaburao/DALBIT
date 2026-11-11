//! The crate's one error type: the kernel's and the polygon crate's errors, and its own range checks.

use std::fmt;

use geom::GeomError;
use poly::PolyError;

/// What went wrong.
#[derive(Clone, Debug, PartialEq)]
pub enum PlanarError {
    /// A size, tolerance or area out of its range (negative, not finite, or zero where it must be positive).
    InvalidValue {
        /// The operation.
        what: &'static str,
        /// The offending value.
        value: f64,
    },
    /// An error from the geometry kernel.
    Geom(GeomError),
    /// An error from the polygon crate.
    Poly(PolyError),
}

impl fmt::Display for PlanarError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidValue { what, value } => write!(f, "planar: {what}: the value {value} is out of range"),
            Self::Geom(e) => write!(f, "planar: {e}"),
            Self::Poly(e) => write!(f, "planar: {e}"),
        }
    }
}

impl std::error::Error for PlanarError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Geom(e) => Some(e),
            Self::Poly(e) => Some(e),
            Self::InvalidValue { .. } => None,
        }
    }
}

impl From<GeomError> for PlanarError {
    fn from(e: GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<PolyError> for PlanarError {
    fn from(e: PolyError) -> Self {
        Self::Poly(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, PlanarError>;

/// `value` when it is finite and at least zero, else an error naming `what`.
pub(crate) fn non_negative(what: &'static str, value: f64) -> Result<f64> {
    if value.is_finite() && value >= 0.0 {
        Ok(value)
    } else {
        Err(PlanarError::InvalidValue { what, value })
    }
}
