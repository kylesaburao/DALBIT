//! The Site's names, one constant table each, so no module writes a name inline: the node kinds and their layers
//! ([`kinds`]), node and source ids and the key tables ([`ids`]), the keep-out classes ([`keepout`]) and the names the
//! page writes ([`rows`]: model families, Meta roles, piece kinds and the section's keys).

pub mod ids;
pub mod keepout;
pub mod kinds;
pub mod rows;

pub use keepout::{KEEP_OUT, KeepOutRow};
pub use kinds::{FILL_ORDER, KINDS, Kind, Layer};
