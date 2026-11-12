//! The Stadium's names, one constant table each, so no module writes a name inline: the node kinds and their layers
//! ([`kinds`]), node ids and key patterns ([`ids`]), the crate-local keep-out classes ([`keepout`]), the Meta groups,
//! sourceIds and model names ([`rows`]), the Meta components ([`components`]) and the door leaves' names ([`doors`]).

pub mod components;
pub mod doors;
pub mod ids;
pub mod keepout;
pub mod kinds;
pub mod rows;

pub use keepout::KEEP_OUT;
pub use kinds::{KINDS, Kind, Layer};
