//! The trim package's names: its items (each one's place in its elements' ids), the study drawing calls whose pieces
//! it sits on, and the joint finish.
//!
//! A site is the builder, helper and html line of a drawing call in the spec, as the study tags its pieces
//! (`study::PieceTag`); the study's builders keep their own line constants private, so the ones the trims read are
//! named here, as `game::show::play` names the ones the show reads.

use seoul_core::consts::towers::TOWERS_TABLE;
use seoul_core::finishes::{FinishKey, FinishSource};

use crate::names::{Builder, Helper};
use crate::study::PieceTag;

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

/// GUST's junction roof eave: `T.ring('giwa', R3, JT - 2, eaveProf(14, 10, 12, 10, 2), 80)` (html line 613).
pub const JUNCTION_EAVE: Site = inline(Builder::Gust, 613);
/// Its lip, which the show plays: `T.ring('line', R3, JT - 2, lipProf(14, 10, 12, 10), 80)` (html line 614).
pub const JUNCTION_LIP: Site = inline(Builder::Gust, 614);
/// GUST's block bands: `band(T, poly, bandY, 22, 30, 25, 25, 120, rec + 1)` (html line 598).
pub const GUST_BAND: Site = Site {
    builder: Builder::Gust,
    helper: Helper::Band,
    line: 598,
};
/// SKY GATE's segment bands: `band(T, poly, bandY, 22, 30, 25, 25, 120, rec + 1)` (html line 897).
pub const GATE_BAND: Site = Site {
    builder: Builder::Gate,
    helper: Helper::Band,
    line: 897,
};
/// SKY GATE's corner masses and leg ends (html line 862).
pub const MASS: Site = inline(Builder::Gate, 862);
/// The light line up each of them, which the show plays (html line 863).
pub const MASS_LINE: Site = Site {
    builder: Builder::Gate,
    helper: Helper::Vline,
    line: 863,
};
/// SKY GATE's terrace slabs (html line 817).
pub const SLAB: Site = inline(Builder::Gate, 817);
/// The lintel (html line 903).
pub const LINTEL: Site = inline(Builder::Gate, 903);
/// The glass under the lintel (html line 904).
pub const LINTEL_GLASS: Site = inline(Builder::Gate, 904);
/// The opening's light lines on its two faces, the jambs' and the heads' (html line 906), which stay steady.
pub const OPENING_LINES: Site = inline(Builder::Gate, 906);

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
