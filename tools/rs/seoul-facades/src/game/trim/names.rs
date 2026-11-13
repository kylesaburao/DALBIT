//! The trim package's names: its items (each one's place in its elements' ids), the study drawing calls whose pieces
//! it sits on, and the joint finish.
//!
//! A site is the builder, helper and html line of a drawing call in the spec, as the study tags its pieces
//! (`study::PieceTag`), its line read from the study's sites (`study::gust::sites`, `study::gate::sites`). [`SITES`]
//! lists them for the detail pass's check that each still draws (`game::drawn`).

use seoul_core::consts::towers::TOWERS_TABLE;
use seoul_core::finishes::{FinishKey, FinishSource};

use crate::names::{Builder, Helper};
use crate::study::PieceTag;
use crate::study::gate::sites::{frames, lintel, segment, terrace};
use crate::study::gust::sites::{block, junction};

/// One item of the trim (the plan's section 4); its number is the first index (`b`) of its elements' ids.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Item {
    /// T6: rafter ends under GUST's junction roof eave.
    Rafters,
    /// T7: tile ridge rolls on a band's giwa top.
    Rolls,
    /// T8: joint bands on SKY GATE's corner masses and leg ends.
    Bands,
    /// T9: cross ribs under SKY GATE's terrace soffits.
    Ribs,
    /// T10: the edge trim round the lintel's underside.
    Lintel,
}

impl Item {
    /// The item's number in the plan (T6 to T10), the `b` of its elements.
    pub const fn index(self) -> u32 {
        match self {
            Self::Rafters => 6,
            Self::Rolls => 7,
            Self::Bands => 8,
            Self::Ribs => 9,
            Self::Lintel => 10,
        }
    }
}

/// A study drawing call: its builder, helper and html line.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Site {
    /// The builder.
    pub builder: Builder,
    /// The helper the call draws through.
    pub helper: Helper,
    /// The html line.
    pub line: u32,
}

impl Site {
    /// Whether `tag`'s piece was drawn by this call.
    pub fn drew(&self, tag: &PieceTag) -> bool {
        tag.builder == self.builder && tag.helper == self.helper && tag.site == self.line
    }
}

/// A call a builder makes itself.
const fn inline(builder: Builder, line: u32) -> Site {
    Site {
        builder,
        helper: Helper::Inline,
        line,
    }
}

/// GUST's junction roof eave: `T.ring('giwa', R3, JT - 2, eaveProf(14, 10, 12, 10, 2), 80)`.
pub const JUNCTION_EAVE: Site = inline(Builder::Gust, junction::ROOF_EAVE);
/// Its lip, which the show plays: `T.ring('line', R3, JT - 2, lipProf(14, 10, 12, 10), 80)`.
pub const JUNCTION_LIP: Site = inline(Builder::Gust, junction::ROOF_LIP);
/// GUST's block bands: `band(T, poly, bandY, 22, 30, 25, 25, 120, rec + 1)`.
pub const GUST_BAND: Site = Site {
    builder: Builder::Gust,
    helper: Helper::Band,
    line: block::BAND,
};
/// SKY GATE's segment bands: `band(T, poly, bandY, 22, 30, 25, 25, 120, rec + 1)`.
pub const GATE_BAND: Site = Site {
    builder: Builder::Gate,
    helper: Helper::Band,
    line: segment::BAND,
};
/// SKY GATE's corner masses and leg ends.
pub const MASS: Site = inline(Builder::Gate, frames::MASS);
/// The light line up each of them, which the show plays.
pub const MASS_LINE: Site = Site {
    builder: Builder::Gate,
    helper: Helper::Vline,
    line: frames::MASS_LINE,
};
/// SKY GATE's terrace slabs.
pub const SLAB: Site = inline(Builder::Gate, terrace::SLAB);
/// The lintel.
pub const LINTEL: Site = inline(Builder::Gate, lintel::LINTEL);
/// The glass under the lintel.
pub const LINTEL_GLASS: Site = inline(Builder::Gate, lintel::UNDER);
/// The opening's light lines on its two faces, the jambs' and the heads', which stay steady.
pub const OPENING_LINES: Site = inline(Builder::Gate, lintel::LINES);

/// Every site above.
pub const SITES: [Site; 10] = [
    JUNCTION_EAVE,
    JUNCTION_LIP,
    GUST_BAND,
    GATE_BAND,
    MASS,
    MASS_LINE,
    SLAB,
    LINTEL,
    LINTEL_GLASS,
    OPENING_LINES,
];

/// `Kit.SeoulTowers`' joint entry: the joint bands' finish.
const JOINT_ENTRY: &str = "TowerJoint";

/// The joint finish, `K:SeoulTowers.TowerJoint`.
pub fn joint() -> FinishKey {
    FinishKey {
        source: FinishSource::Kit {
            table: TOWERS_TABLE.to_owned(),
            entry: JOINT_ENTRY.to_owned(),
        },
        tone: None,
    }
}
