//! The ribs (layer 3, packages P13 and P14): rib frames and the kept crossings ([`frames`]), the node groups
//! ([`nodes`]), the rib parts ([`parts`]) and the diamond cross pieces ([`cross`]). A rib is keyed by its lobe, family
//! and index (`names::rows::family`).
//!
//! The frames' parts (`seoul_roof_ribs_layout.py`, `_stations.py` and `_follow.py`): [`rib`] (the rules, a rib's line,
//! its chords' frames), [`face`] (what an end stops at), [`members`] (the boundary members), [`stop`] (where an end
//! stops), [`follow`] (the fit to S), [`stations`] (a run's stations, the settle and past_end), [`runs`] (a rib's span
//! and holes) and [`lay`] (laying a run).

pub mod cross;
pub mod cross_lay;
pub mod cross_lobe;
pub mod cross_piece;
pub mod emit;
pub mod face;
pub mod follow;
pub mod frames;
pub mod lay;
pub mod members;
pub mod nodes;
pub mod parts;
pub mod pieces;
pub mod reads;
pub mod reserve;
pub mod rib;
pub mod runs;
pub mod stations;
pub mod stop;

use serde::{Deserialize, Serialize};

/// A rib's place: its lobe, family and index.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct RibKey {
    /// The lobe (the Python lobe index).
    pub lobe: u32,
    /// The family (`FIRST`, `SECOND` or `CROSS`).
    pub family: u32,
    /// Its index in the family.
    pub index: u32,
}
