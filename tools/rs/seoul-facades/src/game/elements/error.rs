//! The elements' error: each names the piece, slot or id it is about.

use std::fmt;

use super::kind::Slot;
use crate::names::{ElementId, Helper};
use crate::study::PieceTag;

/// What went wrong placing a piece or writing an element's Models rows.
#[derive(Debug, Clone, PartialEq)]
pub enum ElementError {
    /// Two pieces with one tag: a tag must name one piece.
    Duplicate(PieceTag),
    /// A tower with no glass slices to place its pieces by.
    NoSlices,
    /// A helper the flag rule doesn't list.
    UnlistedHelper(Helper),
    /// A park piece whose site lies in none of the park's sections.
    ParkSite(PieceTag),
    /// A glass face asked for by a tag that drew no glass slice, or a side past its outline.
    NoGlassFace {
        /// The glass prism's tag.
        tag: PieceTag,
        /// The side asked for.
        side: usize,
    },
    /// A show run's piece that the map didn't place, that doesn't play the run's role, or that another run took.
    RunPiece {
        /// The piece.
        tag: PieceTag,
        /// The run's element.
        run: ElementId,
    },
    /// An element asked to be written as a show run's Model that isn't a show run.
    NotARun(ElementId),
    /// A container slot with an index other than 0: the tower's container has one id.
    Container(Slot),
    /// A fit-out slot whose `b` names no fit-out stop (`game::fitout::Stop`).
    FitoutStop(Slot),
    /// A fit-out package's element that isn't a `Fitout` element at one of its own tower's stops.
    FitoutElement {
        /// The package.
        package: &'static str,
        /// The element.
        element: ElementId,
    },
    /// The row writer refused a Models row.
    Rows(String),
}

impl fmt::Display for ElementError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Duplicate(tag) => write!(f, "{tag:?}: two pieces with one tag"),
            Self::NoSlices => write!(f, "the tower has no glass slices to place its pieces by"),
            Self::UnlistedHelper(helper) => write!(f, "{helper}: a helper the flag rule doesn't list"),
            Self::ParkSite(tag) => write!(f, "{tag:?}: a park site in none of the park's sections"),
            Self::NoGlassFace { tag, side } => write!(f, "{tag:?}: no glass slice with a side {side}"),
            Self::RunPiece { tag, run } => write!(f, "{tag:?}: not a piece {run} can take"),
            Self::NotARun(id) => write!(f, "{id}: not a show run"),
            Self::Container(slot) => write!(f, "{slot:?}: a container slot with an index (the container has one id)"),
            Self::FitoutStop(slot) => write!(f, "{slot:?}: a fit-out slot whose b is no fit-out stop"),
            Self::FitoutElement { package, element } => {
                write!(
                    f,
                    "{element}: fit-out package {package} wrote outside its own stops' Fitout elements"
                )
            }
            Self::Rows(why) => write!(f, "the row writer refused a Models row: {why}"),
        }
    }
}

impl std::error::Error for ElementError {}
