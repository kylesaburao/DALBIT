//! The crate's one error type: every fallible step returns it; nothing panics and nothing falls back silently.

use std::fmt;

use geom::GeomError;
use spatial::SpatialError;

/// Which plan a part comes from: A (the reference) or B (the plan compared with it).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Side {
    /// The reference plan.
    A,
    /// The plan compared with it.
    B,
}

impl fmt::Display for Side {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::A => "A",
            Self::B => "B",
        })
    }
}

/// What went wrong.
#[derive(Clone, Debug, PartialEq)]
pub enum PlanDiffError {
    /// A part isn't a solid: a size that isn't positive, or a value that isn't finite.
    Part {
        /// The plan it is in.
        side: Side,
        /// Its index in that plan's parts.
        index: usize,
        /// What the kernel found.
        source: GeomError,
    },
    /// The kernel failed on a derived value (a joined part, a lattice key).
    Geom(GeomError),
    /// The spatial index failed.
    Spatial(SpatialError),
    /// Two region groups or two cases share a name, so the report couldn't tell them apart.
    DuplicateName {
        /// "region group" or "case".
        what: &'static str,
        /// The name.
        name: String,
    },
}

impl fmt::Display for PlanDiffError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Part { side, index, source } => write!(f, "plandiff: part {index} of {side}: {source}"),
            Self::Geom(e) => write!(f, "plandiff: {e}"),
            Self::Spatial(e) => write!(f, "plandiff: {e}"),
            Self::DuplicateName { what, name } => write!(f, "plandiff: two {what}s are named {name:?}"),
        }
    }
}

impl std::error::Error for PlanDiffError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Part { source, .. } | Self::Geom(source) => Some(source),
            Self::Spatial(e) => Some(e),
            Self::DuplicateName { .. } => None,
        }
    }
}

impl From<GeomError> for PlanDiffError {
    fn from(e: GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<SpatialError> for PlanDiffError {
    fn from(e: SpatialError) -> Self {
        Self::Spatial(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, PlanDiffError>;
