//! The peer-page reader: one section's committed pages read through `luaupage` as what another section's checks read
//! (the [`crate::facts::peers`] types), with no section's own rules in it but the Towers classes its readers share.
//!
//! - [`source`]: the section's page files ([`PageTexts`], a graph source item `page.<Section>`) and the section table
//!   they resolve to ([`PageTree`]).
//! - [`rows`]: its Parts rows as solids with their Meta names, each classed by the caller's classifier
//!   ([`rows::peer_rows`]).
//! - [`towers`]: the Towers rows' classifier ([`towers::tower_tag`]) and its classes.
//! - [`tables`]: Towers' terraces, Production's rig ([`tables::Rig`]), portal ([`tables::portal`]) and fixtures.
//! - [`value`]: reading the table's values by key ([`At`]), each miss an error naming the section and the place.
//! - [`key`]: the page keys.

pub mod key;
pub mod rows;
pub mod source;
pub mod tables;
pub mod towers;
pub mod value;

pub use source::{PAGE_DOMAIN, PageText, PageTexts, PageTree};
pub use value::At;
