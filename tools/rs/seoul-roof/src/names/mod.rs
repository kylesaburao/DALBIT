//! The Roof's names, one constant table each, so no module writes a name inline: the node kinds and their layers
//! ([`kinds`]), node and source ids ([`ids`]), the keep-out classes ([`keepout`]), the row names as the Python writes
//! them ([`rows`]), and the page peers' keys and classes ([`peers`]).

pub mod ids;
pub mod keepout;
pub mod kinds;
pub mod peers;
pub mod rows;

pub use keepout::{KEEP_OUT, KeepOutRow};
pub use kinds::{KINDS, Kind, Layer};
