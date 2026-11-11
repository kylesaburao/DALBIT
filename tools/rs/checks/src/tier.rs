//! A check's tier and where it came from.

/// How a check's failure counts.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Tier {
    /// A player could see it (a gap, a hole, a part through a face): its failure is a `FAIL` line and fails the run.
    Blocking,
    /// Its failure is a `WARN` line and doesn't fail the run.
    Warning,
}

/// The tier table's word for [`Tier::Blocking`].
pub const BLOCKING_WORD: &str = "blocking";
/// The tier table's word for [`Tier::Warning`].
pub const WARNING_WORD: &str = "warning";
/// The tier of a check the table doesn't list: blocking until the user's check review assigns it (the director's
/// answer 1, brief 62).
pub const DEFAULT_TIER: Tier = Tier::Blocking;

impl Tier {
    /// The tier a table word names, if any.
    pub fn from_word(word: &str) -> Option<Self> {
        match word {
            BLOCKING_WORD => Some(Self::Blocking),
            WARNING_WORD => Some(Self::Warning),
            _ => None,
        }
    }

    /// The tier's table word.
    pub fn word(self) -> &'static str {
        match self {
            Self::Blocking => BLOCKING_WORD,
            Self::Warning => WARNING_WORD,
        }
    }
}

/// Where a check's tier came from.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TierSource {
    /// The tier table's entry on this line (from 1).
    Table {
        /// The entry's line.
        line: usize,
    },
    /// The table doesn't list the check, so it has [`DEFAULT_TIER`].
    Default,
}

/// A check's tier and its source, as [`crate::TierTable::tier_of`] gives them.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct TierOf {
    /// The tier.
    pub tier: Tier,
    /// Where it came from.
    pub source: TierSource,
}
