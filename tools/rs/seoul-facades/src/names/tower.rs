//! The study's towers and its build order. The study builds `generic` first (a stand-in for the city's other towers,
//! which draws no random number and isn't ported), then SKY GATE, GUST and NEEDLE, from one global random sequence that
//! the lit-room textures start: a tower's start seed is the seed its predecessor leaves.

use super::named_enum;

named_enum! {
    /// A tower the port builds, named by the study's key (its `TOWERS` table and its export's `meta.tower`).
    pub enum StudyTower {
        /// SKY GATE (`buildGate`, with its park and ceiling painting).
        Gate => "gate",
        /// GUST (`buildGust`).
        Gust => "gust",
        /// NEEDLE (`buildNeedle`).
        Needle => "needle",
    }
}

/// The study's key of its generic tower, first in its build order and not ported.
pub const GENERIC_KEY: &str = "generic";

/// Towers the study builds before the ported ones: the generic tower.
const BUILT_BEFORE: usize = 1;

/// The study's build order (its export's `meta.buildOrder`): the generic tower, then [`StudyTower::BUILD_ORDER`].
pub const STUDY_BUILD_ORDER: [&str; BUILT_BEFORE + StudyTower::BUILD_ORDER.len()] = [
    GENERIC_KEY,
    StudyTower::Gate.as_str(),
    StudyTower::Gust.as_str(),
    StudyTower::Needle.as_str(),
];

impl StudyTower {
    /// The ported towers in the study's build order, which is the table's order: each starts from the seed the one
    /// before leaves.
    pub const BUILD_ORDER: [Self; 3] = [Self::Gate, Self::Gust, Self::Needle];

    /// The study's display name (its `TOWERS` table's `name`, the export's `meta.name`).
    pub const fn display_name(self) -> &'static str {
        match self {
            Self::Gate => "SKY GATE",
            Self::Gust => "GUST",
            Self::Needle => "NEEDLE",
        }
    }

    /// The tower's index in [`STUDY_BUILD_ORDER`] (the export's `meta.orderIndex`): the table's order is the build
    /// order.
    pub const fn order_index(self) -> usize {
        BUILT_BEFORE + self as usize
    }
}
