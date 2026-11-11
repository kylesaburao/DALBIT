//! The crate's one error type.

use std::fmt;

use geom::Vec2;
use kit::KitError;

/// What went wrong evaluating a stone spec. The Python raises `ValueError` in each case.
#[derive(Debug)]
pub enum TowerKitError {
    /// A Kit value that couldn't be read.
    Kit(KitError),
    /// A Kit count that isn't a whole, non-negative number (`seoul_towerkit_values.kit_int`).
    KitCount {
        /// The Kit path.
        name: String,
        /// Its value.
        value: f64,
    },
    /// A height outside the form, or one no block covers (`face_section`).
    OutsideForm {
        /// The tower's key.
        key: &'static str,
        /// The height asked.
        z: f64,
    },
    /// A block asked at a height it doesn't hold (`span_at`).
    BlockHeight {
        /// The block's index.
        block: usize,
        /// The height asked.
        z: f64,
    },
    /// A proud or eave outline that isn't counter-clockwise (`face_section`).
    NotCounterClockwise {
        /// The solid's edge kind.
        kind: &'static str,
        /// The height.
        z: f64,
    },
    /// The section's boundary doesn't close (`_chain`).
    Unclosed {
        /// Where the open loop ends.
        at: Vec2,
    },
    /// A direction of no length (`_unit`, `edge_normal`, a zero-length edge).
    ZeroLength {
        /// Where.
        what: &'static str,
    },
    /// An eave ring the law refuses (`eave_ring`, `split`, `_runs`).
    Eave {
        /// Why.
        reason: String,
    },
    /// A height whose section holds no stone (`stone_at`).
    NoStone {
        /// The tower's key.
        key: &'static str,
        /// The height.
        z: f64,
    },
    /// An outline that doubles back where it is pushed (`pushed`).
    Fold {
        /// The corner.
        at: Vec2,
    },
    /// A zone whose `keep_every` is under 1 (`kept_piers`).
    Zone {
        /// Its `keep_every`.
        keep_every: u32,
    },
    /// A NEEDLE fin law whose index names no fin.
    NeedleFin {
        /// The index.
        k: usize,
    },
}

impl fmt::Display for TowerKitError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Kit(e) => write!(f, "seoul-towerkit: {e}"),
            Self::KitCount { name, value } => write!(f, "seoul-towerkit: Kit.{name} is {value}, not a whole count"),
            Self::OutsideForm { key, z } => write!(f, "seoul-towerkit: no block of {key}'s form covers z {z}"),
            Self::BlockHeight { block, z } => write!(f, "seoul-towerkit: block {block} doesn't hold z {z}"),
            Self::NotCounterClockwise { kind, z } => {
                write!(f, "seoul-towerkit: a {kind} outline at z {z} isn't counter-clockwise")
            }
            Self::Unclosed { at } => {
                write!(
                    f,
                    "seoul-towerkit: the section's boundary doesn't close at ({}, {})",
                    at.x, at.y
                )
            }
            Self::ZeroLength { what } => write!(f, "seoul-towerkit: {what}: a zero-length direction"),
            Self::Eave { reason } => write!(f, "seoul-towerkit: the eave: {reason}"),
            Self::NoStone { key, z } => write!(f, "seoul-towerkit: {key} holds no stone at z {z}"),
            Self::Fold { at } => write!(f, "seoul-towerkit: the outline doubles back at ({}, {})", at.x, at.y),
            Self::Zone { keep_every } => write!(f, "seoul-towerkit: a zone's keep_every {keep_every} is under 1"),
            Self::NeedleFin { k } => write!(f, "seoul-towerkit: NEEDLE has no fin {k}"),
        }
    }
}

impl std::error::Error for TowerKitError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Kit(e) => Some(e),
            _ => None,
        }
    }
}

impl From<KitError> for TowerKitError {
    fn from(e: KitError) -> Self {
        Self::Kit(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, TowerKitError>;
