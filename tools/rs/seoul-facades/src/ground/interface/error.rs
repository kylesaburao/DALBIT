//! The interface band's error: an input without the shape the port needs, or a failure in a crate it builds on.

use std::fmt;

/// What went wrong building the interface band.
#[derive(Debug)]
pub enum InterfaceError {
    /// An input that doesn't have the shape the Python's geometry assumes: what it is and why.
    Input {
        /// The tower's key.
        tower: &'static str,
        /// What it is.
        what: &'static str,
        /// Why.
        reason: String,
    },
    /// A proud solid's outlines (`seoul_towerkit`).
    TowerKit(seoul_towerkit::TowerKitError),
    /// A finish key (`seoul_core::finishes`).
    Finish(seoul_core::finishes::FinishError),
    /// A solid (`geom`).
    Geom(geom::GeomError),
    /// A Kit value (`kit`).
    Kit(kit::KitError),
}

/// The interface band's result.
pub type Result<T> = std::result::Result<T, InterfaceError>;

impl InterfaceError {
    /// An input error for `tower`.
    pub fn input(tower: &'static str, what: &'static str, reason: impl Into<String>) -> Self {
        Self::Input {
            tower,
            what,
            reason: reason.into(),
        }
    }
}

impl fmt::Display for InterfaceError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Input { tower, what, reason } => write!(f, "the interface band of {tower}: {what}: {reason}"),
            Self::TowerKit(e) => e.fmt(f),
            Self::Finish(e) => e.fmt(f),
            Self::Geom(e) => e.fmt(f),
            Self::Kit(e) => e.fmt(f),
        }
    }
}

impl std::error::Error for InterfaceError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Input { .. } => None,
            Self::TowerKit(e) => Some(e),
            Self::Finish(e) => Some(e),
            Self::Geom(e) => Some(e),
            Self::Kit(e) => Some(e),
        }
    }
}

impl From<seoul_towerkit::TowerKitError> for InterfaceError {
    fn from(e: seoul_towerkit::TowerKitError) -> Self {
        Self::TowerKit(e)
    }
}

impl From<seoul_core::finishes::FinishError> for InterfaceError {
    fn from(e: seoul_core::finishes::FinishError) -> Self {
        Self::Finish(e)
    }
}

impl From<geom::GeomError> for InterfaceError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<kit::KitError> for InterfaceError {
    fn from(e: kit::KitError) -> Self {
        Self::Kit(e)
    }
}
