//! The ribs (layer 3, packages P13 and P14): rib frames and the kept crossings ([`frames`]), the node groups
//! ([`nodes`]), the rib parts ([`parts`]) and the diamond cross pieces ([`cross`]). A rib is keyed by its lobe, family
//! and index (`names::rows::family`).

pub mod cross;
pub mod frames;
pub mod nodes;
pub mod parts;

/// A rib's place: its lobe, family and index.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct RibKey {
    /// The lobe (the Python lobe index).
    pub lobe: u32,
    /// The family (`FIRST`, `SECOND` or `CROSS`).
    pub family: u32,
    /// Its index in the family.
    pub index: u32,
}
