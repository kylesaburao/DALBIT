//! GUST's junction storey under MOONLIGHT's move (brief 66; `docs/detail-notes/66/move-plan.md` sections 4 and 5): the
//! study's warm prism gives way to clear glazing in GUST's sky-section design at near-view detail, round the
//! building's plate, which becomes the storey's keep-out (`keep::plate`).
//!
//! Everything the move changes in the Towers stands behind one switch, [`GLAZING`], off until b6's turn: with it off,
//! the run is today's.

/// Whether the move's junction stands in the Towers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Switch {
    /// Today's junction: the study's warm prism and its whole storey as the keep-out.
    Off,
    /// The move's: the warm prism replaced by the glazing, the building's plate as the keep-out.
    On,
}

impl Switch {
    /// Whether it is on.
    #[must_use]
    pub const fn is_on(self) -> bool {
        matches!(self, Self::On)
    }
}

/// The run's switch: off until the user accepts b7's near-view design and the move's turn builds it.
pub const GLAZING: Switch = Switch::Off;
