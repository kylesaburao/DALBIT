//! What the bays' runtime finds, made beside the page's parts (`docs/detail-notes/68/runtime.md` "Pads",
//! `proposals.md` (a) to (d)), each with the names [`Values`] reads:
//!
//! - **markers** ([`Marker`]): small invisible parts, decor without a shadow in the Seats' invisible finish as the park
//!   lift's are (`game::hall::lift::MARKER`), each carrying one tagged Attachment with its attributes ([`Mark`]),
//!   whose look is the marker's front (its `v`, Roblox's look): a pad's at its touchdown point on the deck looking out
//!   (the page's +z), the stand's staff post behind the stand looking over it (+z), the bar's between the counter and
//!   the fridge looking over the counter (-x), the desk site at the stand's tablet looking out (+z);
//! - **the pads' edge lights**: each lens a `Led` light ([`PAD_LIGHT`]) shining up, tagged with its bay, its pad's
//!   role and its pad's number ([`LightMark`]); the page's lamps each its group's light ([`lamp_kind`]);
//! - **the stand boxes**: each deck's walking top inside its guard, an invisible part tagged as the updraft's standing
//!   ground (`proposals.md` (c)), its top the deck's top, its inner edge on the guard or the lobby front it adjoins;
//! - **the bar's stools' Seats**: one in each leather top, an invisible upright box Seat (the park's Seat flags and
//!   finish), `Kit.Detail.SEAT_T` thick with its top on the leather's top, the leather's diameter square, its front
//!   (its `v`, the sitter's look) toward the counter;
//! - **the bar's tablet place** ([`Tablet`]): on the counter's top at the page's tablet, looking across the counter
//!   at the stools, its seats the three stools' Seats, each named from [`BAR_STOOLS`];
//! - **the signs**: each of the page's texts on its plate, in the house's label font, lit as a plate.
//!
//! Markers, stand boxes and the stools' Seats are invisible, so they are not placed by layer: nothing can be seen to
//! fight them.

use geom::Milli;
use seoul_core::rows::AttrValue;

use super::table::group;

/// A pad light's Kit.Light kind: a small, shadowless LED wash (`Kit.Light.Led`), shining up out of the lens.
pub const PAD_LIGHT: &str = "Led";
/// The bar's stools' Seat names, in the page's order: the names their tablet place lists them by.
pub const BAR_STOOLS: [&str; 3] = ["SkyBarStool1", "SkyBarStool2", "SkyBarStool3"];
/// A sign's font: the house's label family (`Kit.Display.LabelFont`).
pub const SIGN_FONT: &str = "LabelFont";
/// A sign's style: a plate, lit as the house's wordmark.
pub const SIGN_STYLE: &str = "plate";

/// The Kit.Light kind of a lamp in the page's group `group` (the builder's choice, by what each lamp lights): the
/// lobby's ceiling lines its downlight, the stand's pendant a lamp, the bar's under-counter and fridge lines its back
/// bar light, the signs' light lines a LED wash; `None` for a group with no lamp.
#[must_use]
pub fn lamp_kind(group: &str) -> Option<&'static str> {
    match group {
        group::CEILING => Some("LobbyCeiling"),
        group::STAND => Some("Lamp"),
        group::BAR => Some("BackBar"),
        group::SIGNS | group::BENCH => Some(PAD_LIGHT),
        _ => None,
    }
}

/// One tagged Attachment on a row of its element.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Mark {
    /// The row it hangs on.
    pub row: usize,
    /// Its name: its tag.
    pub name: String,
    /// Its offset from the row's centre, in the row's own plan axes (x along sx, y along sy, z up), on the lattice.
    pub offset: [Milli; 3],
    /// Its tags.
    pub tags: Vec<String>,
    /// Its attributes.
    pub attrs: Vec<(String, AttrValue)>,
}

/// A tag and attributes on one of its element's lights.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LightMark {
    /// The light's index in its element's lights.
    pub light: usize,
    /// Its tags.
    pub tags: Vec<String>,
    /// Its attributes.
    pub attrs: Vec<(String, AttrValue)>,
}

/// What an element of the bays writes beside its rows and lights (`page::hooks::Hook::Marks`).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Marks {
    /// Each ring's row and its bore's diameter, on the lattice.
    pub bores: Vec<(usize, Milli)>,
    /// Tags on rows: the stand boxes'.
    pub part_tags: Vec<(usize, String)>,
    /// The tagged Attachments.
    pub attachments: Vec<Mark>,
    /// The tagged lights.
    pub lights: Vec<LightMark>,
}

/// The bar's tablet place, as the page's hook writes it.
#[derive(Clone, Debug, PartialEq)]
pub struct Tablet {
    /// The counter top's row: the place's part.
    pub table: usize,
    /// The plan direction of the counter's side the place stands at, toward the stools.
    pub out: geom::Vec3,
    /// The place's inset from that side's edge: the page's tablet's.
    pub inset: f64,
    /// Its menu place.
    pub place: String,
    /// Its key.
    pub key: String,
    /// Its MENU title.
    pub title: String,
    /// Its seats: each a Seat row of its element and its name.
    pub seats: Vec<(usize, &'static str)>,
}
