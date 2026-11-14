//! The Towers section's page groups (brief 62 item 7a): each page holds the elements from its start up to the next
//! start, in id order ([`seoul_core::assemble::grouped`]), so a change to one element rewrites only its own page and the
//! section module's table.
//!
//! The starts are fixed here, never chosen from the pages' sizes: each tower's container begins the tower's first page,
//! and the other starts cut its elements, at a kind or a kind's first index, into pages well under `MODULE_CAP`, with
//! room for each group to grow. A page that outgrows the cap is a blocking error naming its group: add a start inside
//! it here (the pages after it renumber).

use seoul_core::decode::section_segment;

use crate::page::element::{ROWS_KIND, SECTION};
use crate::run::error::Result;

/// Each page's start, an element id (as [`crate::names::ElementId`] writes it) or a prefix of one, in id order.
pub const PAGE_STARTS: [&str; 26] = [
    "towers.Gust",
    "towers.Gust.detail.0",
    "towers.Gust.detail.15",
    "towers.Gust.detail.2",
    "towers.Gust.detail.3",
    "towers.Gust.glazing.2",
    "towers.Gust.rooms.3",
    "towers.Gust.slice.0",
    "towers.Gust.slice.1",
    "towers.Gust.slice.2",
    "towers.Gust.slice.3.1",
    "towers.Gust.slice.3.7",
    "towers.Needle",
    "towers.Needle.crown.22",
    "towers.Needle.detail.21",
    "towers.Needle.glazing.4",
    "towers.Needle.show.chamfer_line",
    "towers.SkyGate",
    "towers.SkyGate.ceiling.1",
    "towers.SkyGate.ceiling.2",
    "towers.SkyGate.ceiling.3",
    "towers.SkyGate.detail.0",
    "towers.SkyGate.garden_fit.1006",
    "towers.SkyGate.lobby.2",
    "towers.SkyGate.rooms.0",
    "towers.SkyGate.slice.0",
];

/// The starts as `seoul_core` ids' prefixes (each start under the section's [`ROWS_KIND`], as
/// [`crate::page::element::rows_id`] writes an element's id).
pub fn starts() -> Result<Vec<String>> {
    PAGE_STARTS
        .iter()
        .map(|s| Ok(seoul_core::ElementId::of(&section_segment(SECTION), ROWS_KIND, s)?.to_string()))
        .collect()
}
