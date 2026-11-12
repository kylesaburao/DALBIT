//! [`PrimaryError`]: why a primary (the trusses, band, a tower, its keep-outs, its seat or the shell) failed, where the
//! Python would raise; it is a [`crate::RoofError`] through `RoofError::Primary`.

use std::fmt;

use geom::{GeomError, Vec2};
use poly::PolyError;
use seoul_core::SeoulError;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roofshell::ShellError;
use seoul_towerkit::TowerKitError;

/// What went wrong.
#[derive(Debug)]
pub enum PrimaryError {
    /// The archive gives no radial truss.
    NoTruss,
    /// The stadium's joints hold no joint for the tower.
    NoJoint(TowerKey),
    /// No rig envelope marks the tower it is exposed at (`seoul_towers_facade_recess.exposed`'s marked rule; the
    /// touching rule isn't ported).
    Unmarked,
    /// A tower isn't a kit tower (every tower is, roof-interfaces spec 0.1).
    NotKit(TowerKey),
    /// A polygon to offset or a gap that can't be: its corner count and gap.
    Offset {
        /// The corners.
        corners: usize,
        /// The gap.
        gap: f64,
    },
    /// A ray from the root misses what it must meet: what, and its bearing.
    RayMisses {
        /// What it misses.
        what: &'static str,
        /// The bearing.
        bearing: f64,
    },
    /// A spine's end plate stays inside its tower's outline set back by its own width (`seat_on_face`).
    PlateInside(TowerKey),
    /// The tower edge folds with no vertex turning toward the stage (`unfolded`).
    Fold(Vec2),
    /// A tower edge chord comes nearer a keep-out than its clearance less the lattice step (decision 2's guarantee).
    ChainClear {
        /// The chord's index.
        chord: usize,
        /// Its least distance.
        distance: f64,
        /// The least it may be.
        least: f64,
    },
    /// seoul-core failed (an archive object of another kind, a fact's helper).
    Core(SeoulError),
    /// geom failed.
    Geom(GeomError),
    /// poly failed.
    Poly(PolyError),
    /// The Shell failed.
    Shell(ShellError),
    /// The stone evaluator failed.
    TowerKit(TowerKitError),
}

impl fmt::Display for PrimaryError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NoTruss => f.write_str("the archive gives no radial truss"),
            Self::NoJoint(t) => write!(f, "the stadium's joints hold no joint for {}", t.key()),
            Self::Unmarked => f.write_str("no rig envelope marks the tower it is exposed at"),
            Self::NotKit(t) => write!(f, "{} isn't a kit tower", t.key()),
            Self::Offset { corners, gap } => write!(f, "an offset of {corners} corners by {gap}"),
            Self::RayMisses { what, bearing } => write!(f, "the ray at {bearing} misses {what}"),
            Self::PlateInside(t) => write!(
                f,
                "{}'s spine end plate stays inside its outline set back its width",
                t.key()
            ),
            Self::Fold(p) => write!(
                f,
                "the tower edge folds at {p:?} with no vertex turning toward the stage"
            ),
            Self::ChainClear { chord, distance, least } => {
                write!(
                    f,
                    "tower edge chord {chord} stands {distance} off a keep-out, under {least}"
                )
            }
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::Geom(e) => write!(f, "geom: {e}"),
            Self::Poly(e) => write!(f, "poly: {e}"),
            Self::Shell(e) => write!(f, "shell: {e}"),
            Self::TowerKit(e) => write!(f, "towerkit: {e}"),
        }
    }
}

impl std::error::Error for PrimaryError {}

impl From<SeoulError> for PrimaryError {
    fn from(e: SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<GeomError> for PrimaryError {
    fn from(e: GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<PolyError> for PrimaryError {
    fn from(e: PolyError) -> Self {
        Self::Poly(e)
    }
}

impl From<ShellError> for PrimaryError {
    fn from(e: ShellError) -> Self {
        Self::Shell(e)
    }
}

impl From<TowerKitError> for PrimaryError {
    fn from(e: TowerKitError) -> Self {
        Self::TowerKit(e)
    }
}

/// A primary's result.
pub type Result<T> = std::result::Result<T, PrimaryError>;
