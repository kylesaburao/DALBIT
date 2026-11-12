//! Production's cross-section fact types (`docs/detail-notes/62/rust-production-stadium.md` section 3.1), one file per
//! family, each field in the Python table's order:
//!
//! - [`compounds`] holds [`CompoundIndex`], [`RiserBox`], [`CompoundRow`] and its parts;
//! - [`rig`] holds [`PortalTop`], [`PaHang`] (the ring and hanger facts are [`crate::facts::peers`]' `RigRing` and
//!   `Hanger`);
//! - [`show`] holds [`Spots`], [`Detail`], [`MonitorRow`], [`SoundPoint`], [`LaserSets`];
//! - [`fixtures`] holds [`FixtureRow`], [`LedRun`], [`FixtureRows`];
//! - [`domains`] holds [`ArchDomain`] with [`stadium_domain`], [`ShowRun`] (both show sections write them);
//! - [`anchors`] holds [`Anchors`].

pub mod anchors;
pub mod compounds;
pub mod domains;
pub mod fixtures;
pub mod rig;
pub mod show;

#[cfg(test)]
mod tests;

pub use anchors::{Anchors, Ceiling, GapHeights, Halo, RingGap, Stands};
pub use compounds::{
    ArrayModule, Cabinet, CabinetKind, CompoundIndex, CompoundMember, CompoundRow, Gate, Ladder, Pylon, PylonArray,
    RiserBox,
};
pub use domains::{ArchDomain, RunModel, ShowRun, stadium_domain};
pub use fixtures::{Family, FixtureGroup, FixtureRow, FixtureRows, LedRun};
pub use rig::{PaHang, PortalTop};
pub use show::{
    Approach, DeckSet, Detail, DjSpot, Emitter, FixtureSizes, Floor, LaserPost, LaserSets, MonitorRow, Parapet,
    SoundPoint, Spots, Walk, Zone,
};
