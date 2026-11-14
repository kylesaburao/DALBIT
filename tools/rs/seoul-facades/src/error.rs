//! The crate's one error type.

use std::fmt;

use crate::game::elements::ElementError;
use crate::game::strips::StripError;
use crate::lower::LowerError;
use crate::names::{Builder, StudyFn};

/// What went wrong.
#[derive(Debug, Clone, PartialEq)]
pub enum FacadeError {
    /// A study function whose wave-1 package hasn't ported it yet.
    Unported(StudyFn),
    /// A key that a name table doesn't hold.
    UnknownKey {
        /// The table's type.
        table: &'static str,
        /// The key read.
        key: String,
    },
    /// An element id that isn't of the form `towers.<tower>.<kind>.<b>.<f>.<t>`, `towers.<tower>` or
    /// `towers.<tower>.show.<role>.<n>`: the text read.
    ElementId(String),
    /// A data file cut from the study (`data/`) that doesn't hold what its reader expects.
    Data {
        /// The file, under `data/`.
        file: &'static str,
        /// What is wrong with it.
        detail: String,
    },
    /// A study piece the lowering (stage 2) or a game package couldn't make into rows.
    Lower(LowerError),
    /// A piece or slot the element map (L7) couldn't place, or a Models row it couldn't write.
    Elements(ElementError),
    /// An inset strip a detail package couldn't lay on its host (`game::strips`).
    Strip(StripError),
    /// A study drawing call a detail package reads that drew nothing in a tower its builder drew (`game::drawn`).
    Undrawn {
        /// The call's builder.
        builder: Builder,
        /// The call's html line.
        site: u32,
    },
    /// The move's junction (`game::junction`, brief 66) missing what it needs: why.
    Junction(&'static str),
    /// The park's runtime hooks (brief 67: the tablet place, the glow's spill) missing what they need: why.
    Park(&'static str),
    /// The sky car's bays (`game::skycar`, brief 68) missing what they need: why.
    SkyCar(&'static str),
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, FacadeError>;

impl fmt::Display for FacadeError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unported(func) => {
                write!(
                    f,
                    "{} (study line {}): unported (its package hasn't filled it)",
                    func.as_str(),
                    func.line()
                )
            }
            Self::UnknownKey { table, key } => write!(f, "{table}: no key {key:?}"),
            Self::ElementId(text) => write!(
                f,
                "{text:?} is not an element id (towers.<tower>.<kind>.<b>.<f>.<t>, towers.<tower> or \
                 towers.<tower>.show.<role>.<n>)"
            ),
            Self::Data { file, detail } => write!(f, "data/{file}: {detail}"),
            Self::Lower(err) => write!(f, "the lowering: {err}"),
            Self::Elements(err) => write!(f, "the elements: {err}"),
            Self::Strip(err) => write!(f, "the strips: {err}"),
            Self::Undrawn { builder, site } => write!(
                f,
                "{}'s html line {site} drew no piece, though a detail package reads its pieces",
                builder.as_str()
            ),
            Self::Junction(why) => write!(f, "the junction: {why}"),
            Self::Park(why) => write!(f, "the park's runtime hooks: {why}"),
            Self::SkyCar(why) => write!(f, "the sky car's bays: {why}"),
        }
    }
}

impl std::error::Error for FacadeError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Lower(err) => Some(err),
            Self::Elements(err) => Some(err),
            Self::Strip(err) => Some(err),
            _ => None,
        }
    }
}

impl From<LowerError> for FacadeError {
    fn from(err: LowerError) -> Self {
        Self::Lower(err)
    }
}

impl From<ElementError> for FacadeError {
    fn from(err: ElementError) -> Self {
        Self::Elements(err)
    }
}

impl From<StripError> for FacadeError {
    fn from(err: StripError) -> Self {
        Self::Strip(err)
    }
}
