//! The lowering's error: every piece the map can't lower names itself by its tag.

use std::fmt;

use crate::study::PieceTag;

/// What went wrong in the lowering.
#[derive(Debug, Clone, PartialEq)]
pub enum LowerError {
    /// A box matrix whose columns aren't square to each other (no part can be sheared).
    Shear {
        /// The box.
        tag: PieceTag,
        /// The largest dot product of two normalized columns.
        cosine: f64,
    },
    /// A piece with no extent where it needs one (a zero column, a zero-length extrusion, a flat section).
    Degenerate {
        /// The piece.
        tag: PieceTag,
        /// What has no extent.
        what: &'static str,
    },
    /// A lowered part thinner than [`crate::lower::limits::MIN_THICKNESS`].
    Thin {
        /// The piece it lowers.
        tag: PieceTag,
        /// Its thinnest size.
        size: f64,
    },
    /// A lowered part longer than [`crate::lower::limits::MAX_PART`].
    Long {
        /// The piece it lowers.
        tag: PieceTag,
        /// Its longest size.
        size: f64,
    },
    /// A prism or section outline that isn't convex.
    NotConvex {
        /// The piece.
        tag: PieceTag,
    },
    /// A piece no rule maps: an error, never a skip.
    Unmapped {
        /// The piece.
        tag: PieceTag,
        /// Why no rule takes it.
        why: &'static str,
    },
    /// A declared joint (`game::layers::place_joined`) that names no other part of its placing: a part standing on
    /// itself or on an index past the parts, or a joint given for an index past the parts.
    Joint {
        /// The standing part's piece, or the placing's first part's for a joint past the parts.
        tag: PieceTag,
        /// The standing part's index.
        part: usize,
        /// The index it stands on.
        on: usize,
        /// How many parts the placing has.
        parts: usize,
    },
    /// The set-back's index of the placed parts failed (a part's bounds aren't finite).
    Index {
        /// The index's error.
        why: String,
    },
    /// The map's totals differ from stage 1's.
    Count {
        /// What was counted.
        what: &'static str,
        /// Stage 1's count.
        stage1: usize,
        /// The map's count.
        mapped: usize,
    },
}

/// The lowering's result.
pub type Result<T> = std::result::Result<T, LowerError>;

impl fmt::Display for LowerError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Shear { tag, cosine } => write!(f, "{tag:?}: a sheared box (column cosine {cosine})"),
            Self::Degenerate { tag, what } => write!(f, "{tag:?}: {what} has no extent"),
            Self::Thin { tag, size } => write!(f, "{tag:?}: a lowered part {size} thick"),
            Self::Long { tag, size } => write!(f, "{tag:?}: a lowered part {size} long"),
            Self::NotConvex { tag } => write!(f, "{tag:?}: the outline isn't convex"),
            Self::Unmapped { tag, why } => write!(f, "{tag:?}: unmapped ({why})"),
            Self::Joint { tag, part, on, parts } => {
                write!(
                    f,
                    "{tag:?}: part {part} stands on part {on}, not another of the placing's {parts} parts"
                )
            }
            Self::Index { why } => write!(f, "the set-back's index: {why}"),
            Self::Count { what, stage1, mapped } => {
                write!(f, "{what}: stage 1 has {stage1}, the map {mapped}")
            }
        }
    }
}

impl std::error::Error for LowerError {}
