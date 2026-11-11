//! The crate's one error type: its own checks and the errors of the crates it calls.

use std::fmt;

use geom::GeomError;
use graph::GraphError;
use planar::PlanarError;
use spatial::SpatialError;

use crate::name::{CLASS_CHARS, CLEARANCE_NAME_CHARS};

/// What went wrong.
#[derive(Debug)]
pub enum KeepOutError {
    /// A class name that is empty or holds a character outside [`crate::CLASS_CHARS`].
    BadClass {
        /// The name given.
        name: String,
    },
    /// A clearance's constant name that is empty or holds a character outside [`crate::CLEARANCE_NAME_CHARS`].
    BadClearanceName {
        /// The name given.
        name: String,
    },
    /// A clearance value that is negative or not finite.
    BadClearanceValue {
        /// The constant's name.
        name: String,
        /// The value given.
        value: f64,
    },
    /// An operation got an empty class list: it would clear nothing, so it is refused rather than passing silently.
    NoClasses {
        /// The operation.
        what: &'static str,
    },
    /// Two keep-outs with one key (owner and index): an owner's keep-outs come from more than one producer list.
    DuplicateKey {
        /// The owner.
        owner: String,
        /// The index within the owner's keep-outs.
        index: usize,
    },
    /// Two tiles hold different keep-outs under one key: they were built from different producer outputs.
    ConflictingEntry {
        /// The owner.
        owner: String,
        /// The index within the owner's keep-outs.
        index: usize,
    },
    /// A tile grid whose origin isn't finite or whose tile size isn't finite and above zero.
    BadTileGrid {
        /// What is wrong.
        what: &'static str,
        /// The offending value.
        value: f64,
    },
    /// A box or tile key lies beyond the grid's index range ([`crate::MAX_TILE_KEY`] tiles from the origin).
    TileRange,
    /// A box touches more tiles than [`crate::MAX_TILES_PER_BOX`].
    TooManyTiles {
        /// The tiles it touches (saturating).
        count: u64,
    },
    /// A tool or section name holding the id separator, so the tile id's kind wouldn't be its third segment.
    BadTileIdPart {
        /// The text given.
        text: String,
    },
    /// The geometry kernel failed.
    Geom(GeomError),
    /// A planar cut failed.
    Planar(PlanarError),
    /// The spatial index failed.
    Spatial(SpatialError),
    /// A node id couldn't be made.
    Graph(GraphError),
}

impl fmt::Display for KeepOutError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::BadClass { name } => write!(
                f,
                "keepout: the class {name:?} isn't a non-empty name of {CLASS_CHARS:?}"
            ),
            Self::BadClearanceName { name } => {
                write!(
                    f,
                    "keepout: the clearance name {name:?} isn't a non-empty name of {CLEARANCE_NAME_CHARS:?}"
                )
            }
            Self::BadClearanceValue { name, value } => {
                write!(f, "keepout: the clearance {name} = {value} isn't finite and at least 0")
            }
            Self::NoClasses { what } => write!(f, "keepout: {what}: no classes given, so nothing would be cleared"),
            Self::DuplicateKey { owner, index } => {
                write!(
                    f,
                    "keepout: two keep-outs {owner}#{index}: an owner's keep-outs come from one producer list"
                )
            }
            Self::ConflictingEntry { owner, index } => {
                write!(
                    f,
                    "keepout: tiles disagree on keep-out {owner}#{index}: they were built from different outputs"
                )
            }
            Self::BadTileGrid { what, value } => write!(f, "keepout: tile grid: {what} {value}"),
            Self::TileRange => write!(f, "keepout: a box lies beyond the tile grid's index range"),
            Self::TooManyTiles { count } => write!(f, "keepout: a box touches {count} tiles, over the cap"),
            Self::BadTileIdPart { text } => write!(f, "keepout: {text:?} isn't one id segment"),
            Self::Geom(e) => write!(f, "keepout: {e}"),
            Self::Planar(e) => write!(f, "keepout: {e}"),
            Self::Spatial(e) => write!(f, "keepout: {e}"),
            Self::Graph(e) => write!(f, "keepout: {e}"),
        }
    }
}

impl std::error::Error for KeepOutError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Geom(e) => Some(e),
            Self::Planar(e) => Some(e),
            Self::Spatial(e) => Some(e),
            Self::Graph(e) => Some(e),
            _ => None,
        }
    }
}

impl From<GeomError> for KeepOutError {
    fn from(e: GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<PlanarError> for KeepOutError {
    fn from(e: PlanarError) -> Self {
        Self::Planar(e)
    }
}

impl From<SpatialError> for KeepOutError {
    fn from(e: SpatialError) -> Self {
        Self::Spatial(e)
    }
}

impl From<GraphError> for KeepOutError {
    fn from(e: GraphError) -> Self {
        Self::Graph(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, KeepOutError>;
